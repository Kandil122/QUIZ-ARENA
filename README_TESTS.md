# Quiz Arena Test Package

This package runs the unit, widget and Android integration tests with one
command. It builds the debug APK, installs it on one Android emulator or
device, captures adb logcat and saves timestamped logs.

## Prerequisites

1. Flutter 3.47 or newer and Dart 3.13 or newer.
2. Android SDK Platform Tools with `adb` on `PATH`, or install Android SDK
   at the standard location used by Android Studio.
3. Node.js and `npx`.
4. JDK 21 or newer for Firebase CLI emulator support.
5. One connected, authorized Android emulator or device.
6. The Firebase project configuration in `firebase.json`,
   `lib/firebase_options.dart` and `android/app/google-services.json`.

If the emulator needs internet access, leave the Android emulator online.
The local Auth and Firestore emulator endpoints are reached through
`10.0.2.2:9099` and `10.0.2.2:8080`.

## Start an emulator

In Android Studio, open Device Manager and start an API 33 or newer Android
emulator. Verify it is visible:

```powershell
adb devices
flutter devices
```

## Run everything

From the project root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\auto_test.ps1
```

To select a device when multiple devices are connected:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\auto_test.ps1 -DeviceId emulator-5554
```

The script:

1. Builds `build/app/outputs/flutter-apk/app-debug.apk`.
2. Installs the debug APK on the selected Android device.
3. Runs `flutter test`.
4. Clears and captures adb logcat.
5. Runs `flutter test integration_test -d <device>` with local Firebase Auth
   and Firestore emulators.
6. Prints passed/failed summaries and exits non-zero on any failure.
7. Creates a timestamped submission ZIP by default.

Use `-SkipSubmissionZip` only when a submission package is not wanted.

## Logs and package

All timestamped output is in `logs/`:

- `logs/unit_<timestamp>.log` - build, install and unit/widget test output
- `logs/integration_<timestamp>.log` - emulator integration-test output
- `logs/logcat_<timestamp>.log` - adb logcat from the integration run

The default submission package is written to:

- `submission/QuizArena-Test-Package-<timestamp>.zip`

## Troubleshooting

- **No authorized device:** start or unlock the emulator and accept the USB
  debugging prompt.
- **ADB not found:** add `%LOCALAPPDATA%\Android\Sdk\platform-tools` to
  `PATH`, or set `ANDROID_SDK_ROOT`/`ANDROID_HOME`.
- **Firebase emulator Java error:** install JDK 21 or newer and make sure
  `JAVA_HOME` points to it.
- **Emulator ports are busy:** stop other Firebase emulator processes, then
  rerun the command.
