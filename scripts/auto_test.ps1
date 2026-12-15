<#
.SYNOPSIS
  Builds and installs the debug APK, then runs the unit and widget tests.

.DESCRIPTION
  Run from any directory:
      powershell -ExecutionPolicy Bypass -File scripts\auto_test.ps1
  Use -DeviceId when more than one Android device is connected.
#>

param(
    [string]$DeviceId
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$logDirectory = Join-Path $root 'logs'
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$logPath = Join-Path $logDirectory "unit_$timestamp.log"

New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null

function Write-Log {
    param([string]$Message)

    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Invoke-LoggedCommand {
    param(
        [string]$Executable,
        [string[]]$Arguments,
        [string]$Description
    )

    Write-Log "$Description`: $Executable $($Arguments -join ' ')"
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
        Add-Content -LiteralPath $logPath -Value $text -Encoding UTF8
    }

    if ($exitCode -ne 0) {
        Write-Log "$Description failed with exit code $exitCode."
    }

    return [PSCustomObject]@{
        ExitCode = $exitCode
        Output = $output
    }
}

try {
    Push-Location $root
    Write-Log 'Starting unit and widget test run.'

    $flutter = Get-Command flutter -ErrorAction SilentlyContinue
    if (-not $flutter) {
        throw 'Flutter was not found on PATH.'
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
        throw "Flutter tests failed with exit code $($tests.ExitCode)."
    }

    Write-Log 'Build, install, and unit/widget tests completed successfully.'
    exit 0
}
catch {
    Write-Log "FAILED: $($_.Exception.Message)"
    exit 1
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
}
