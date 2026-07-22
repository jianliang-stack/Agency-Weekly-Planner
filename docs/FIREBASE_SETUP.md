# Firebase Setup

One-time steps to connect this app to a real Firebase project. Run everything
from the project root (`Agency Weekly Planner/`) in PowerShell.

## 1. Generate the Flutter platform scaffolding

The repo currently only has `lib/`, `pubspec.yaml`, etc. — no `web/`, `android/`,
`.metadata`. Generate them (safe: merges in, does not touch your existing `lib/`):

```powershell
flutter create .
```

## 2. Install the Firebase CLI and FlutterFire CLI

```powershell
npm install -g firebase-tools
firebase login

dart pub global activate flutterfire_cli
```

If `flutterfire` isn't recognized afterward, add Dart's pub global bin folder
to your PATH: `%USERPROFILE%\AppData\Local\Pub\Cache\bin`.

## 3. Create the Firebase project

Either in the console (**console.firebase.google.com** → Add project), or:

```powershell
firebase projects:create asm-success-planner
```

(Project IDs are globally unique — pick something else if that's taken.)

## 4. Enable Authentication (Email/Password)

Console → your project → **Build → Authentication → Get started** →
**Sign-in method** tab → enable **Email/Password**.

There is no self-registration screen in this app by design (see
`docs/FIRESTORE_SCHEMA.md`, decision #1 — role/agency are admin-provisioned,
not user-selected). You'll add users manually in step 7.

## 5. Create the Firestore database

Console → **Build → Firestore Database → Create database** → **Production mode**
→ pick a region close to your users.

## 6. Wire the Flutter app to the project

```powershell
flutterfire configure
```

Select your project, and when asked which platforms, choose **web** (and
others if you want them). This overwrites the stub `lib/firebase_options.dart`
with real config — safe to commit, it contains public client identifiers, not
secrets.

## 7. Deploy the security rules and index

```powershell
firebase use asm-success-planner
firebase deploy --only firestore:rules,firestore:indexes
```

This pushes `firestore.rules` (RBAC enforcement — matches
`SessionProvider.canEdit()` in the app) and `firestore.indexes.json` (needed
for the manager's "TEAM VIEW" query).

## 8. Provision your first user(s)

The app refuses to let anyone in without a matching `users/{uid}` Firestore
document (`AuthStatus.unprovisioned` → blocked screen). For each person:

1. Console → **Authentication → Users → Add user** → email + password.
   Copy the generated **User UID**.
2. Console → **Firestore Database → Start collection** → collection ID `users`
   → **Document ID**: paste that UID → add fields:

   | Field | Type | Example |
   |---|---|---|
   | email | string | `manager@asm.com` |
   | username | string | `Alex Tan` |
   | agencyId | string | `ASM` |
   | role | string | `manager` |
   | managerUid | string or null | *(null for a manager)* |
   | active | boolean | `true` |
   | createdAt | timestamp | *(now)* |
   | updatedAt | timestamp | *(now)* |

   For an advisor, set `role: advisor` and `managerUid` to the manager's UID
   (that's what makes them show up in the manager's TEAM VIEW dropdown).

Repeat for at least one manager + one advisor to exercise the RBAC paths.

## 9. Run it

```powershell
flutter pub get
flutter run -d chrome
```

## 10. (Later) Deploy to Firebase Hosting

```powershell
flutter build web
firebase deploy --only hosting
```
