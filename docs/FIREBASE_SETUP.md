# Firebase setup

**Owner:** Member D · **Issue:** #49 (D-01)

The project uses the free **Spark** plan only: Firebase Authentication plus Cloud Firestore. The spec forbids Cloud Functions and the paid Blaze plan, so **never attach a billing account**.

| Item | Value |
|---|---|
| Firebase project name | `Quiz Arena` |
| Project ID | `quiz-arena-742ef` |
| Plan | Spark (no billing account) |
| Auth providers | Email/Password, Anonymous |
| Firestore location | `eur3 (europe-west)` (closest multi-region to Egypt; cannot be changed later) |
| Android package | `com.quizarena.quiz_arena` (registered in D-02 with `flutterfire configure`) |

## 1. Create the project

1. Go to <https://console.firebase.google.com> and click **Create a project**.
2. Name: `Quiz Arena`. Write the generated **Project ID** in the table above.
3. **Google Analytics: turn it off.** We don't use it, and it adds setup steps.
4. Click **Create project**. New projects are on Spark by default.

Check that no billing is attached: **⚙ Project settings → Usage and billing → Details & settings** must say **Spark plan**. Don't click "Upgrade".

## 2 and 3. Sign-in providers, Firestore, rules and indexes (done from the repo)

Steps 2 and 3 are **configuration as code**. The settings live in the repo, and one command applies them:

| File | What it sets |
|---|---|
| `firebase.json` | Auth providers (`emailPassword`, `anonymous`) and the Firestore database (`(default)`, location `eur3`) |
| `.firebaserc` | Default project `quiz-arena-742ef` |
| `firebase/firestore.rules` | Security rules (temporary development rules until D-17 #65) |
| `firebase/firestore.indexes.json` | The two composite indexes for `challenges` (see `docs/FIRESTORE.md`, section 4) |

Apply or re-apply them (needs the Firebase CLI and a login with an account that has access to the project):

```powershell
npm install -g firebase-tools
firebase login
firebase deploy --only auth,firestore
```

The first deploy enables the Firestore API, creates the database in `eur3`, turns on Email/Password and Anonymous sign-in, publishes the rules and builds the indexes. Running it again only updates what changed. When D-17 replaces the rules, edit `firebase/firestore.rules` and run `firebase deploy --only firestore:rules`.

Notes:
- The auth deploy created a **"Default Web App"** in the project. The CLI needs one to turn on sign-in providers. It's harmless, and the Android app is added separately in D-02.
- Password recovery uses Firebase's built-in reset email. Nothing else to set up.
- New rules take about a minute to take effect after a deploy.

### Current development rules

Any signed-in user (including anonymous guests) can read and write, and everyone else is refused. Never use `allow read, write: if true;`, which would open the database to anyone on the internet.

### Verified on 2026-12-07

- Anonymous sign-in and email sign-up work (Identity Toolkit API).
- Signed-in write, read and delete in Firestore: allowed (HTTP 200).
- Read or write without sign-in: refused (HTTP 403).
- The test users and test document were deleted afterwards.

## 4. Give the team access

**⚙ Project settings → Users and permissions → Add member:**

| Who | Role |
|---|---|
| Patrick (A), George (B), Moaz (C) | **Editor** (can see data and indexes while testing) |
| Instructor (optional, for grading) | **Viewer** |

## 5. Android app connection: D-02 (#50), done

The Android app `com.quizarena.quiz_arena` is registered in the project, and `main.dart` calls `Firebase.initializeApp` before the first frame. To regenerate the config (for example after adding a platform), run:

```powershell
dart pub global activate flutterfire_cli
flutterfire configure --project=quiz-arena-742ef --platforms=android
```

This creates `lib/firebase_options.dart` and `android/app/google-services.json`. Both are safe to commit to our **private** repo: they identify the project, while access is controlled by Auth and the security rules.

## 6. Testing sign-in on a device: D-07 (#55)

`integration_test/auth_flow_test.dart` runs register, login, password reset, guest and sign-out through the real screens and the real Firebase SDK. Firebase Auth itself runs in the **local Firebase emulator**, so no test accounts reach the live project. Start an Android emulator, then run:

```powershell
firebase emulators:exec --only auth "flutter test integration_test/auth_flow_test.dart"
```

The Firebase emulator needs JDK 21 or newer. The application entry point uses real Firebase sign-in; the auth-flow test overrides only the auth repository so it can exercise the local emulator.

### MS2 real-provider navigation

`integration_test/ms2_navigation_test.dart` signs up against the local Auth and
Firestore emulators, then exercises the real-provider app through packs,
leaderboard, profile, settings, game setup, a trivia round, and Results. The
trivia API needs internet access. With an Android emulator running, execute:

```powershell
npx --yes firebase-tools emulators:exec --project quiz-arena-742ef --only auth,firestore "flutter test integration_test/ms2_navigation_test.dart -d emulator-5554"
```

## 7. Testing unique nicknames: D-08 (#56)

`integration_test/nickname_race_test.dart` signs in two players at once and has both reserve the same nickname. Auth and Firestore run in the local emulators, so nothing is written to the live project. Start an Android emulator, then run:

```powershell
firebase emulators:exec --only auth,firestore "flutter test integration_test/nickname_race_test.dart"
```

Exactly one reservation succeeds. The other is told the nickname is taken. Registration through the app creates `profiles/{uid}` in the same transaction as `nicknames/{nicknameLower}`.

Leaderboard queries use the indexes in `docs/FIRESTORE.md`, section 4. Ordering `profiles` by `totalPoints` and `weekly/{weekId}/entries` by `bestPoints` uses Firestore's automatic single-field indexes. The two composite indexes for challenges are in `firebase/firestore.indexes.json`.

## Checklist for #49

- [x] Project created, Project ID written above
- [ ] Usage and billing shows **Spark** (no billing account): check in the console
- [x] Email/Password enabled
- [x] Anonymous enabled
- [x] Firestore created in `eur3`, development rules published, indexes built
- [ ] Teammates added as Editors
- [ ] `docs/FIRESTORE.md` approved by C (scores) and B (challenge questions)
