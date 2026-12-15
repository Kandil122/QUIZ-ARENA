<# 
.SYNOPSIS
  Builds, installs and runs unit, widget and integration tests on Android.

.DESCRIPTION
  Run from any directory:
      powershell -ExecutionPolicy Bypass -File scripts\auto_test.ps1
  Use -DeviceId when more than one Android device is connected.
#>

param(
    [string]$DeviceId,
    [switch]$SkipSubmissionZip
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$logDirectory = Join-Path $root 'logs'
$submissionDirectory = Join-Path $root 'submission'
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$unitLogPath = Join-Path $logDirectory "unit_$timestamp.log"
$integrationLogPath = Join-Path $logDirectory "integration_$timestamp.log"
$logcatPath = Join-Path $logDirectory "logcat_$timestamp.log"

New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null

function Write-Log {
    param(
        [string]$Message,
        [string]$LogPath = $unitLogPath
    )

    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Write-Host $line
    Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
}

function Invoke-LoggedCommand {
    param(
        [string]$Executable,
        [string[]]$Arguments,
        [string]$Description,
        [string]$LogPath = $unitLogPath
    )

    Write-Log "$Description`: $Executable $($Arguments -join ' ')" -LogPath $LogPath
    $global:LASTEXITCODE = 0
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $Executable @Arguments 2>&1)
        $exitCode = $global:LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    foreach ($line in $output) {
        $text = [string]$line
        Write-Host $text
        Add-Content -LiteralPath $LogPath -Value $text -Encoding UTF8
    }

    if ($exitCode -ne 0) {
        Write-Log "$Description failed with exit code $exitCode." -LogPath $LogPath
    }

    return [PSCustomObject]@{
        ExitCode = $exitCode
        Output = $output
    }
}

function Get-PassFailCounts {
    param(
        [string[]]$Lines,
        [string]$DefaultName
    )

    $passed = 0
    $failed = 0
    foreach ($line in $Lines) {
        $text = [string]$line
        if ($text -match 'All tests passed!' -and $text -match '\+(?<count>\d+):') {
            $passed = [int]$Matches['count']
        }
        elseif ($text -match 'Some tests failed!' -or $text -match '\-\d+.*\[[Ee]\]' -or $text -match 'Test failed') {
            $failed += 1
        }
    }

    if ($passed -eq 0 -and $failed -eq 0) {
        return [PSCustomObject]@{ Name = $DefaultName; Passed = 0; Failed = 0 }
    }
    return [PSCustomObject]@{ Name = $DefaultName; Passed = $passed; Failed = $failed }
}

try {
    Push-Location $root
    Write-Log 'Starting the complete test package.' -LogPath $unitLogPath

    $flutter = Get-Command flutter -ErrorAction SilentlyContinue
    if (-not $flutter) {
        throw 'Flutter was not found on PATH.'
    }

    $npx = Get-Command npx -ErrorAction SilentlyContinue
    if (-not $npx) {
        throw 'npx was not found on PATH. It is required for the local Firebase emulators.'
    }

    $adb = Get-Command adb -ErrorAction SilentlyContinue
    if ($adb) {
        $adbPath = $adb.Source
    }
    else {
        $sdkRoots = @(
            $env:ANDROID_SDK_ROOT
            $env:ANDROID_HOME
            (Join-Path $env:LOCALAPPDATA 'Android\Sdk')
        ) | Where-Object { $_ }

        $adbPath = $null
        foreach ($sdkRoot in $sdkRoots) {
            $candidate = Join-Path $sdkRoot 'platform-tools\adb.exe'
            if (Test-Path -LiteralPath $candidate) {
                $adbPath = $candidate
                break
            }
        }

        if (-not $adbPath) {
            throw 'ADB was not found on PATH or in the standard Android SDK locations.'
        }
    }

    $deviceCheck = Invoke-LoggedCommand -Executable $adbPath -Arguments @('devices', '-l') -Description 'Checking connected Android devices'
    if ($deviceCheck.ExitCode -ne 0) {
        throw 'Could not query Android devices with adb.'
    }

    $connectedDevices = @()
    foreach ($line in $deviceCheck.Output) {
        if ([string]$line -match '^\s*(\S+)\s+device(?:\s|$)') {
            $connectedDevices += $Matches[1]
        }
    }

    if ($DeviceId) {
        if ($connectedDevices -notcontains $DeviceId) {
            throw "Requested device '$DeviceId' is not connected and authorized."
        }
        $selectedDevice = $DeviceId
    }
    elseif ($connectedDevices.Count -gt 0) {
        $selectedDevice = $connectedDevices[0]
    }
    else {
        throw 'No connected, authorized Android device or emulator was found.'
    }

    Write-Log "Using Android device '$selectedDevice'."

    $build = Invoke-LoggedCommand -Executable $flutter.Source -Arguments @('build', 'apk', '--debug', '--no-pub') -Description 'Building debug APK'
    if ($build.ExitCode -ne 0) {
        throw 'APK build failed.'
    }

    $apkPath = Join-Path $root 'build\app\outputs\flutter-apk\app-debug.apk'
    if (-not (Test-Path -LiteralPath $apkPath)) {
        throw "Expected APK was not created: $apkPath"
    }

    $install = Invoke-LoggedCommand -Executable $adbPath -Arguments @('-s', $selectedDevice, 'install', '-r', $apkPath) -Description 'Installing debug APK'
    if ($install.ExitCode -ne 0) {
        throw 'APK installation failed.'
    }

    $tests = Invoke-LoggedCommand -Executable $flutter.Source -Arguments @('test') -Description 'Running unit and widget tests'
    if ($tests.ExitCode -ne 0) {
        throw "Unit/widget tests failed with exit code $($tests.ExitCode)."
    }

    & $adbPath -s $selectedDevice logcat -c
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not clear adb logcat.'
    }

    $logcatProcess = Start-Process -FilePath $adbPath `
        -ArgumentList "-s $selectedDevice logcat -v threadtime" `
        -RedirectStandardOutput $logcatPath `
        -PassThru `
        -WindowStyle Hidden

    Write-Log 'Starting integration tests with local Firebase emulators.' -LogPath $integrationLogPath
    $integrationCommand = "flutter test integration_test -d $selectedDevice"
    $integration = Invoke-LoggedCommand `
        -Executable $npx.Source `
        -Arguments @(
            '--yes',
            'firebase-tools@13.35.1',
            'emulators:exec',
            '--project',
            'quiz-arena-742ef',
            '--only',
            'auth,firestore',
            $integrationCommand
        ) `
        -Description 'Running integration tests on the emulator' `
        -LogPath $integrationLogPath

    if ($logcatProcess -and -not $logcatProcess.HasExited) {
        $logcatProcess.Kill()
        $logcatProcess.WaitForExit()
    }

    if ($integration.ExitCode -ne 0) {
        throw "Integration tests failed with exit code $($integration.ExitCode)."
    }

    $unitSummary = Get-PassFailCounts -Lines $tests.Output -DefaultName 'Unit/widget'
    $integrationSummary = Get-PassFailCounts -Lines $integration.Output -DefaultName 'Integration'

    $summary = @(
        '[SUMMARY] Unit/widget: passed={0}, failed={1}' -f $unitSummary.Passed, $unitSummary.Failed
        '[SUMMARY] Integration: passed={0}, failed={1}' -f $integrationSummary.Passed, $integrationSummary.Failed
        '[SUMMARY] Unit log: {0}' -f $unitLogPath
        '[SUMMARY] Integration log: {0}' -f $integrationLogPath
        '[SUMMARY] Logcat: {0}' -f $logcatPath
    )

    foreach ($line in $summary) {
        Write-Log $line -LogPath $unitLogPath
        Write-Log $line -LogPath $integrationLogPath
    }

    if (-not $SkipSubmissionZip) {
        New-Item -ItemType Directory -Path $submissionDirectory -Force | Out-Null
        $zipPath = Join-Path $submissionDirectory "QuizArena-Test-Package-$timestamp.zip"
        $stageDirectory = Join-Path $root "build\test-package-$timestamp"

        New-Item -ItemType Directory -Path $stageDirectory -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $root 'README.md') -Destination $stageDirectory
        Copy-Item -LiteralPath (Join-Path $root 'README_TESTS.md') -Destination $stageDirectory
        Copy-Item -LiteralPath (Join-Path $root 'firebase.json') -Destination $stageDirectory
        Copy-Item -LiteralPath (Join-Path $root 'scripts') -Destination $stageDirectory -Recurse
        Copy-Item -LiteralPath (Join-Path $root 'integration_test') -Destination $stageDirectory -Recurse
        Copy-Item -LiteralPath (Join-Path $root 'docs') -Destination $stageDirectory -Recurse
        $stageLogsDirectory = Join-Path $stageDirectory 'logs'
        New-Item -ItemType Directory -Path $stageLogsDirectory -Force | Out-Null
        Copy-Item -LiteralPath $unitLogPath -Destination $stageLogsDirectory
        Copy-Item -LiteralPath $integrationLogPath -Destination $stageLogsDirectory
        Copy-Item -LiteralPath $logcatPath -Destination $stageLogsDirectory

        if (Test-Path -LiteralPath $zipPath) {
            Remove-Item -LiteralPath $zipPath -Force
        }
        Compress-Archive -Path (Join-Path $stageDirectory '*') -DestinationPath $zipPath
        Remove-Item -LiteralPath $stageDirectory -Recurse -Force

        Write-Log "Submission test package created: $zipPath"
        Write-Log "Submission test package created: $zipPath" -LogPath $integrationLogPath
    }

    Write-Host 'Build, install, unit/widget tests and integration tests completed successfully.'
    exit 0
}
catch {
    if (Get-Variable logcatProcess -ErrorAction SilentlyContinue) {
        if ($logcatProcess -and -not $logcatProcess.HasExited) {
            $logcatProcess.Kill()
            $logcatProcess.WaitForExit()
        }
    }
    Write-Log "FAILED: $($_.Exception.Message)" -LogPath $unitLogPath
    exit 1
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
}
