<#
.SYNOPSIS
  Fails if a widget under lib/features/ uses a hard-coded colour or text style.
  Owner: Member A.

.DESCRIPTION
  Spec requirement #1: colours, text styles and spacing come only from the theme.
  Run before every PR, from the project root:
      powershell -ExecutionPolicy Bypass -File scripts\check_style.ps1
  Exit code 0 = clean, 1 = violations found.
#>

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$features = Join-Path $root 'lib\features'

# Patterns that mean "not from the theme"
$patterns = @(
    '(?<![\w.])Colors\.',  # Colors.red, Colors.white ... (not colors.primary or QuizColors.light)
    'Color\(0x',         # Color(0xFF123456)
    'Color\.fromARGB\(',
    'Color\.fromRGBO\(',
    '(?<![\w.])TextStyle\('  # literal TextStyle(...) instead of textTheme.*
)

if (-not (Test-Path $features)) {
    Write-Host "No lib/features folder yet: nothing to check."
    exit 0
}

$files = Get-ChildItem -Path $features -Recurse -Filter '*.dart'
$hits = @()
foreach ($pattern in $patterns) {
    if ($files) {
        $hits += $files | Select-String -Pattern $pattern -CaseSensitive
    }
}

if ($hits.Count -gt 0) {
    Write-Host "Hard-coded styles found in lib/features/ ($($hits.Count)):" -ForegroundColor Red
    $hits | Sort-Object Path, LineNumber -Unique | ForEach-Object {
        $rel = $_.Path.Substring($root.Length + 1)
        Write-Host ("  {0}:{1}: {2}" -f $rel, $_.LineNumber, $_.Line.Trim())
    }
    Write-Host "Use Theme.of(context).colorScheme / textTheme / theme extensions instead."
    exit 1
}

Write-Host "Style check passed: no hard-coded colours or text styles in lib/features/." -ForegroundColor Green
exit 0
