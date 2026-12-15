# integration_test/

**Owner:** B (solo flow), C (offline flow), D (auth + challenge flow)

End-to-end tests that run on the emulator.

| Test | What it proves | Needs |
|---|---|---|
| `offline_flow_test.dart` (C-15) | A solo game played offline from the question cache is saved, queued as a pending score, and uploaded exactly once when the connection returns, even after more reconnects. | Emulator only. The trivia API and Firestore are fakes and the database is a temporary file, so no Firebase emulator or network is used. |
| `auth_flow_test.dart` | Register, login, reset, guest and sign-out on the real screens. | Firebase Auth emulator |
| `ms2_navigation_test.dart` | Real providers through the MS2 screens and a game. | Firebase Auth + Firestore emulators |
| `nickname_race_test.dart` | Two players reserving the same nickname. | Firebase Auth + Firestore emulators |

Run the offline flow test (the auto-test script can call it as is):

```
flutter test integration_test/offline_flow_test.dart -d emulator-5554
```

See `docs/FIREBASE_SETUP.md` for the commands of the tests that need the Firebase emulators.
