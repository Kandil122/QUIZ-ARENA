# scripts/

**Owner:** A

`check_style.ps1` (hard-coded style check) and `auto_test.ps1` (build, install,
and run unit/widget/integration tests).

Run the auto-test script from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\auto_test.ps1
```

The script selects the first connected, authorized Android device. To choose a
specific device when several are connected, pass its ADB serial:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\auto_test.ps1 -DeviceId emulator-5554
```

Each run writes timestamped unit, integration and logcat logs to `logs/`.
The script exits non-zero if ADB/device detection, APK build or installation,
unit/widget tests or integration tests fail.

See `README_TESTS.md` for prerequisites, emulator setup and log locations.
