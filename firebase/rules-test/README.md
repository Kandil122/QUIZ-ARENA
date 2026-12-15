# firebase/rules-test/

**Owner:** D · **Issue:** #65 (D-17)

Tests for `firebase/firestore.rules`, run against the local Firestore
emulator. Every write mirrors what the app's repositories do (same
documents, fields and transactions), so the app is allowed and a cheating
client is refused.

## Run

Needs Node 18+, Java 11+ and the Firebase CLI. From the repository root:

```
npm --prefix firebase/rules-test install
firebase emulators:exec --only firestore --project demo-quiz-arena "npm --prefix firebase/rules-test test"
```

The `demo-` project id keeps the emulator fully offline: nothing touches
the real project.

## Deploy

After the tests pass:

```
firebase deploy --only firestore:rules
```
