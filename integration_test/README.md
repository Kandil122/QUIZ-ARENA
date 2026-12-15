# integration_test/

**Owner:** B (solo flow), C (offline flow), D (auth + challenge flow)

End-to-end tests that run on the emulator.

| Test | What it proves | Needs |
|---|---|---|
| `solo_game_test.dart` (B-16) | A solo game on the real Setup and Question screens ends in Results, the match is in the history and exactly one new pending score is queued. | Emulator only. The questions come from the fake trivia repository (the mocked API) and the player, the history and the queue are the app's fakes, so no internet is needed. |
| `offline_flow_test.dart` (C-15) | A solo game played offline from the question cache is saved, queued as a pending score, and uploaded exactly once when the connection returns, even after more reconnects. | Emulator only. The trivia API and Firestore are fakes and the database is a temporary file, so no Firebase emulator or network is used. |
| `auth_flow_test.dart` | Register, login, reset, guest and sign-out on the real screens. | Firebase Auth emulator |
| `ms2_navigation_test.dart` | Real providers through the MS2 screens and a game. | Firebase Auth + Firestore emulators |
| `nickname_race_test.dart` | Two players reserving the same nickname. | Firebase Auth + Firestore emulators |

Run the solo game test or the offline flow test (the auto-test script can call them as they are):

```
flutter test integration_test/solo_game_test.dart -d emulator-5554
flutter test integration_test/offline_flow_test.dart -d emulator-5554
```

See `docs/FIREBASE_SETUP.md` for the commands of the tests that need the Firebase emulators.
