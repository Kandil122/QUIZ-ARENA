# Quiz Arena

A competitive Flutter trivia game: timed rounds, pass-and-play, friend challenges and global leaderboards.
CSE 431 / CSE 442 Mobile Programming, Fall 2026, Major Task, Option 2.

## Requirements

- Flutter 3.47 or newer (stable channel), with Dart 3.13 or newer
- Android Studio with the **Flutter** and **Dart** plugins
- An Android emulator (API 24 or newer). API 33 or newer is recommended so you can test notification permissions.
- JDK 17 or newer (the one bundled with Android Studio works)

Check your setup with `flutter doctor`.

## First-time setup

```powershell
git clone <repo-url>
cd QUIZ-ARENA
flutter pub get
flutter test
```

### Open in Android Studio

1. **File → Open…** and select the `QUIZ-ARENA` folder (the one that contains `pubspec.yaml`).
2. If Android Studio asks, set the Flutter SDK path (**Settings → Languages & Frameworks → Flutter**).
3. Start an emulator from **Device Manager**, pick it in the device dropdown, and press **Run ▶** (`main.dart`).

From the command line, use `flutter run` instead.

## API environments

The app reads `ENV` at compile time. It defaults to `dev` when the define is
omitted. Both environments use Open Trivia DB; development enables Dio request
logs, while production disables them.

```powershell
# Development
flutter run --dart-define=ENV=dev
flutter build apk --debug --dart-define=ENV=dev

# Production
flutter run --release --dart-define=ENV=prod
flutter build apk --release --dart-define=ENV=prod
```

In Android Studio, add `--dart-define=ENV=dev` or
`--dart-define=ENV=prod` to the run configuration's additional run arguments.

## Before every pull request

Run these from the project root. All of them must pass.

```powershell
flutter analyze
dart format --output=none --set-exit-if-changed lib test
flutter test
powershell -ExecutionPolicy Bypass -File scripts\check_style.ps1
```

`check_style.ps1` rejects hard-coded colours (`Colors.`, `Color(0x…)`) and literal `TextStyle(` inside `lib/features/`.
Colours, text styles and spacing must come from the theme.

To build and install the debug APK on a connected Android device and run the
unit/widget tests with a timestamped log:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\auto_test.ps1
```

Choose a device explicitly with `-DeviceId <adb-serial>` if multiple devices
are connected. Unit, integration and logcat logs are timestamped in `logs/`.

For the complete unit, widget and integration test package, including Firebase
emulators, adb logcat and the submission ZIP, see [README_TESTS.md](README_TESTS.md).

## Project structure (MVVM)

```
lib/
  main.dart        entry point (A)
  app/             app shell, router/, di/           (A; one routes/providers file per member)
  core/            config, theme, errors, responsive, widgets, connectivity, validation
  domain/          models, repository interfaces, game logic (pure Dart)
  data/            remote/trivia (A), remote/firebase (D), local + sync (C), repositories
  services/        voice (B), notifications (D)
  features/        one folder per screen: view + view_model + widgets
test/              core (A), game (B), data (C), social (D), fixtures
integration_test/  end-to-end flows on the emulator
scripts/           style check and auto-test script (A)
docs/              report chapters and design notes
```

Every folder has a `README.md` that names its owner. Only the owner edits a path without asking. For anyone else's path, open a PR and request the owner's review.

Layer rule: `features/` imports only from `domain/`, `core/` and `services/`, never from `data/`. View-models get repositories through the DI providers.

## Shared files

- `pubspec.yaml` and `android/app/src/main/AndroidManifest.xml` already contain every package and permission the app needs. **Do not edit them.** If you need a new package, open an issue for Member A.
- Firebase config (`google-services.json`) is added by Member D in D-02.

## Branches

- `main`: release only. It moves at MS1, MS2 and Final, and gets a tag for each.
- `develop`: the integration branch. Open your PRs against it.
- Feature branches: `<member-letter>/<issue#>-<short-name>`, for example `b/23-scoring-engine`.
- Use merge or rebase-merge, not squash, so everyone's commit history is kept.
