# Workspace/System Summary (Top-level + Key Config)

## Scope & Privacy
- I **cannot browse your entire computer** from here.
- This report is based **only on the files visible in the current workspace** and a few key config files you allowed me to read (`pubspec.yaml`, `firebase.json`, plus the top-level listing).

## What this workspace appears to be
- **Project name:** `asm_success_planner`
- **Type:** **Flutter (Dart)** application, with indications of **Flutter Web** support.
- **Stated description (pubspec):** “ASM Success Planner - Flutter Web migration with Firebase backend and RBAC.”
- **Version:** `1.0.0+1`
- **Dart SDK constraint:** `>=3.3.0 <4.0.0`

## Top-level structure (as listed)
| Path | Likely purpose |
|---|---|
| `lib/` | Main Flutter/Dart application source code |
| `test/` | Unit/widget tests |
| `web/` | Web-specific Flutter assets/bootstrap |
| `docs/` | Documentation |
| `media/` | Images/media assets |
| `index.html` | Web entry HTML (commonly used for Flutter Web hosting) |
| `.gitignore` | Git ignore rules |
| `.metadata` | Flutter project metadata |
| `pubspec.yaml` / `pubspec.lock` | Dart/Flutter package manifest and lockfile |
| `analysis_options.yaml` | Dart analyzer + lint rules |
| `devtools_options.yaml` | Dart DevTools configuration |
| `firebase.json` | Firebase configuration (hosting + Firestore rules/indexes) |
| `firestore.rules` | Firestore security rules |
| `firestore.indexes.json` | Firestore composite indexes |
| `.continue/` | Tooling/assistant configuration folder (likely for local dev tooling) |
| `README.md` | Currently the default Flutter template README |

## Key dependencies (from `pubspec.yaml`)
### Firebase / backend
| Package | Purpose |
|---|---|
| `firebase_core` | Initializes Firebase in Flutter |
| `firebase_auth` | Authentication |
| `cloud_firestore` | Firestore database access |
| *(commented)* `cloud_functions` | Planned/optional Cloud Functions integration |
| *(commented)* `firebase_app_check` | Planned/optional App Check hardening |

### App architecture / UI
| Package | Purpose |
|---|---|
| `provider` | State management |
| `go_router` | Routing (supports guarded/redirect logic; good for RBAC) |
| `fl_chart` | Charts/visualization |

### Export / reporting & utilities
| Package | Purpose |
|---|---|
| `csv` | CSV export |
| `path_provider` | OS temp/app directories for exports (non-web targets) |
| `share_plus` | Share sheet for exported reports (non-web targets) |
| `intl` | Date/week formatting |
| `collection` | Helpers like grouping and safe lookups |
| `equatable` | Value equality for models |
| `uuid` | Local temporary IDs |

### Dev dependencies (testing/dev harness)
| Package | Purpose |
|---|---|
| `flutter_test` | Flutter test framework |
| `flutter_lints` | Lint rules |
| `fake_cloud_firestore` | In-memory Firestore for tests/dev |
| `firebase_auth_mocks` | Mock auth for tests/dev |

## Firebase configuration (from `firebase.json`)
### Firestore
- Rules file: `firestore.rules`
- Indexes file: `firestore.indexes.json`

### Hosting
- Hosting public output directory: `build/web` (standard Flutter Web build output)
- Single-page app rewrite:
  - All routes (`"source": "**"`) rewrite to `/index.html`
  - This supports client-side routing (e.g., `go_router` deep links)

### FlutterFire configuration hint
- References generated options file: `lib/firebase_options.dart`
- Firebase project id: `asm-success-planner`
- Web configuration id present (Firebase app configuration for web)

## What I infer about the system/project goals
- This is a **planner application** being built/migrated to **Flutter Web**.
- It uses **Firebase Auth + Firestore** and likely implements **role-based access control (RBAC)** (explicitly mentioned in the description and consistent with router guards).
- It includes **reporting/export features** (CSV; plus share/export support for non-web platforms) and **charts** for analytics/visualizations.
- There is attention to testability/dev workflow via **fake Firebase** packages.

## If you want, I can refine this report
If you want a slightly deeper “key-file” summary without scanning everything, tell me and I can also read:
- `analysis_options.yaml` (lint/analyzer rules)
- `firestore.rules` and `firestore.indexes.json` (security posture + indexing strategy)
- `web/` and `lib/` entry points (e.g., `lib/main.dart`) to identify actual screens/modules and RBAC routing rules

END