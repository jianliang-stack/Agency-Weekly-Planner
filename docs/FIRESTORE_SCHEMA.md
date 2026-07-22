# Firestore Data Architecture

Maps the legacy `mockDB` (in-memory JS object, keyed by `self` / `adv1` / `adv2`) onto
persistent, rule-securable Firestore collections.

## Design decisions (flagged for review)

1. **Role is no longer client-selectable.** The login screen's "Select Role" dropdown is
   replaced by a `role` field read from the user's `users/{uid}` document (provisioned by an
   admin/manager, never writable by the user themselves). This is a hard requirement once real
   auth is in play — a client-selected role is not RBAC, it's a suggestion. Self-service
   registration (RegistrationScreen) still can't write `role` directly — it only creates a
   `pending_approvals` request; an admin's approval (AdminDashboardScreen) is what actually
   provisions the `users/{uid}` doc. See "`pending_approvals/{uid}`" below.
2. **Manager → Advisor relationship is explicit**, via `managerUid` on the advisor's user doc,
   replacing the hardcoded `adv1` / `adv2` mock dropdown. A manager's "My Team" list becomes a
   live query: `users.where('managerUid', isEqualTo: currentUid)`.
3. **Agency is a field, not a separate database.** `agencyId` lives on the user doc
   (`"ASM" | "Agency A" | "Agency B"`). Simpler than nested `agencies/{id}/users/...` and fine at
   this scale; flag if you expect agencies to need fully isolated data/rules later, since that's a
   bigger structural change.
4. **Per-user private subcollections**, not one giant flat collection — makes Firestore security
   rules trivial (`request.auth.uid == uid`, plus a manager/admin override) and keeps queries scoped.
5. **`leaderNotes` is now scoped per week** (moved onto `matrixWeeks/{weekId}`) instead of one
   global field with no history, since it conceptually tracks the manager's comment on *that
   week's* activity. This is a deliberate improvement over the original — say so if you'd rather
   keep a single running note.

## Collections

### `users/{uid}`
Profile + RBAC anchor. Document ID = Firebase Auth UID.

| Field | Type | Notes |
|---|---|---|
| uid | string | mirrors doc id |
| email | string | from Firebase Auth |
| username | string | display name |
| agencyId | string | `ASM` \| `Agency A` \| `Agency B` |
| role | string | `manager` \| `advisor` \| `admin` — write-protected by rules |
| managerUid | string? | null for manager/admin; set for advisors |
| active | bool | soft-disable instead of deleting |
| createdAt | Timestamp | |
| updatedAt | Timestamp | |

### `users/{uid}/prospects/{prospectId}`
Project 100 registry. One doc per row in the original `appData.prospects` array. Adds a
`status: "prospect" | "customer"` the original didn't have — the Convert button in
Project100Screen flips it, and the Prospect Garden widget reflects it visually.

### `users/{uid}/policies/{policyId}`
Monthly Policies Record. One doc per row in `appData.policies`.

### `users/{uid}/followUps/{followUpId}`
Follow Up Particular List. One doc per row in `appData.followUps`.
Adds a `resolved: bool` the original didn't have (suggested improvement — lets you filter out
stale follow-ups instead of the list growing forever).

### `users/{uid}/plannerWeeks/{weekId}`
Doc ID = ISO week string, e.g. `"2026-W28"` (matches the `<input type="week">` value directly).
Replaces the flat `${week}_${day}_act_${index}` / `${week}_${day}_rem_${index}` key soup with a
structured map:

```
{
  weekId: "2026-W28",
  days: {
    Mon: [ { hour: "08:00 AM", activityCode: "A", remarks: "..." }, ...17 slots ],
    Tue: [ ... ],
    ...
    Sun: [ ... ]
  },
  updatedAt: Timestamp
}
```

### `users/{uid}/matrixWeeks/{weekId}`
Doc ID = ISO week string. Replaces the flat `${activityId}_${day}` keys.

```
{
  weekId: "2026-W28",
  entries: {
    make_apt: { Mon: 0, Tue: 0, ..., Sun: 0 },
    apt:      { Mon: 0, ... },
    ...
  },
  leaderNotes: "Manager comment for this week",
  updatedAt: Timestamp
}
```

### `pending_approvals/{uid}`
Doc ID = the requester's Firebase Auth uid. Spark-plan stand-in for a verification-email flow —
RegistrationScreen creates one of these instead of triggering an email; AdminDashboardScreen
listens for `status == 'pending'` and lets an admin Approve (which provisions `users/{uid}` and
optionally assigns `managerUid`) or Reject.

| Field | Type | Notes |
|---|---|---|
| uid | string | mirrors doc id |
| email | string | |
| username | string | |
| requestedRole | string | `manager` \| `advisor` — never `admin`, that's console-only |
| agencyId | string | as typed at registration |
| managerUid | string? | set by the admin at approval time, advisor requests only |
| status | string | `pending` \| `approved` \| `rejected` |
| reviewNote | string? | optional rejection reason |
| createdAt | Timestamp | |
| reviewedAt | Timestamp? | |
| reviewedBy | string? | admin's uid |

### `users/{uid}/settings/dashboard`
Singleton doc for the Module 4 target inputs and Module 2 recruiting inputs (previously plain
`<input>` values with no persistence at all).

```
{ targetFyc: 10000, actualFycOverride: null, recBYB: 0, recTraining: 0, updatedAt: Timestamp }
```
`actualFycOverride` is null by default because `actualFyc` is normally *derived* from summing
`policies.fyc` (see `renderPolicies()` in the original) — kept nullable in case you want a manual
override path later.

## Security rules shape (preview only — full rules ship in Phase 3)

- A user may read/write their own `users/{uid}/**` subcollections.
- A `manager` may **read** `users/{advisorUid}/**` only where
  `get(/databases/$(db)/documents/users/$(advisorUid)).data.managerUid == request.auth.uid`,
  and may **write only** `matrixWeeks/{weekId}.leaderNotes` on that advisor's data — mirrors
  `applyPermissions()` in the original, where a manager viewing another user can edit nothing
  except the leader notes textarea.
- An `admin` may **read** everything, **write** nothing (matches the original's blanket
  `el.disabled = true` for admins).
- No client may write their own `role`, `managerUid`, or `agencyId` on `users/{uid}` — those are
  admin-provisioned fields.
