# Firebase setup

**Owner:** Member D · **Issue:** #49 (D-01)

The project uses the free **Spark** plan only: Firebase Authentication plus Cloud Firestore. The spec forbids Cloud Functions and the paid Blaze plan, so **never attach a billing account**.

| Item | Value |
|---|---|
| Firebase project name | `Quiz Arena` |
| Project ID | `<fill in after step 1>` |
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

## 2. Enable sign-in providers

**Build → Authentication → Get started → Sign-in method:**

1. **Email/Password**: Enable. Leave "Email link (passwordless sign-in)" **off**. Save.
2. **Anonymous**: Enable. Save. This is guest mode.

Password recovery uses Firebase's built-in reset email. Nothing else to set up.

## 3. Create the Firestore database

**Build → Firestore Database → Create database:**

1. Edition and ID: Standard, `(default)`.
2. Location: **`eur3 (europe-west)`**.
3. Start in **production mode**, which locks everything. Then replace the rules with the development rules below.

### Temporary development rules (until D-17 #65)

**Firestore Database → Rules**, paste and **Publish**:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // DEVELOPMENT ONLY: any signed-in user (including guests) can read and write.
    // Replaced by the real rules in D-17 (#65) before the final delivery.
    match /{document=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

Never use `allow read, write: if true;`. That would open the database to anyone on the internet.

## 4. Give the team access

**⚙ Project settings → Users and permissions → Add member:**

| Who | Role |
|---|---|
| Patrick (A), George (B), Moaz (C) | **Editor** (can see data and indexes while testing) |
| Instructor (optional, for grading) | **Viewer** |

## 5. Indexes

The two composite indexes for `challenges` (see `docs/FIRESTORE.md`, section 4) are created in D-12. The easiest way: run the query once, then open the link in the error message, which pre-fills the index.

## 6. Next step: D-02 (#50)

D-02 connects the Flutter app to this project:

```powershell
dart pub global activate flutterfire_cli
npm install -g firebase-tools     # needs Node.js
firebase login
flutterfire configure --project=<project-id> --platforms=android
```

This creates `lib/firebase_options.dart` and `android/app/google-services.json`. Both are safe to commit to our **private** repo: they identify the project, while access is controlled by Auth and the security rules.

## Checklist for #49

- [ ] Project created, Project ID written above
- [ ] Usage and billing shows **Spark** (no billing account)
- [ ] Email/Password enabled
- [ ] Anonymous enabled
- [ ] Firestore created in `eur3`, development rules published
- [ ] Teammates added as Editors
- [ ] `docs/FIRESTORE.md` approved by C (scores) and B (challenge questions)
