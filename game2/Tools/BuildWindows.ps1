$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
$LogPath = Join-Path $Root "BuildLog.txt"
$PresetName = "Windows Desktop"
$OutputRel = "Builds/Windows/Emberfall.exe"
$OutputAbs = Join-Path $Root "Builds\Windows\Emberfall.exe"

$GodotCmd = Get-Command godot -ErrorAction SilentlyContinue
if ($GodotCmd) {
    $Godot = $GodotCmd.Source
} else {
    $Godot = (Read-Host "Enter path to Godot 4.8 executable").Trim().Trim('"')
}

function Run-Godot {
    param([string]$Stage, [string[]]$Arguments)
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host $Stage -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Cyan

    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $out = & $Godot @Arguments 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev

    $out | ForEach-Object {
        $line = "$_"
        Write-Host $line
        Add-Content -Path $LogPath -Value $line
    }

    if ($code -ne 0) {
        throw "$Stage failed (exit $code). See BuildLog.txt."
    }
}

$TemplatesDir = Join-Path $env:APPDATA "Godot\export_templates\4.8.stable"
if (-not (Test-Path (Join-Path $TemplatesDir "windows_release_x86_64.exe"))) {
    Write-Host "WARNING: Godot 4.8.stable Windows export templates were not found in:" -ForegroundColor Yellow
    Write-Host "  $TemplatesDir" -ForegroundColor Yellow
    Write-Host "Install them from Editor > Manage Export Templates, or extract windows_* and version.txt" -ForegroundColor Yellow
    Write-Host "from Godot_v4.8-stable_export_templates.tpz into that folder." -ForegroundColor Yellow
}

New-Item -ItemType Directory -Path (Split-Path -Parent $OutputAbs) -Force | Out-Null

Add-Content -Path $LogPath -Value ""
Add-Content -Path $LogPath -Value "=== WINDOWS EXPORT $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ==="

Run-Godot "STEP 1 - IMPORTING PROJECT ASSETS" @("--headless", "--path", $Root, "--import")
Run-Godot "STEP 2 - EXPORTING WINDOWS RELEASE" @("--headless", "--path", $Root, "--export-release", $PresetName, $OutputRel)

if (-not (Test-Path $OutputAbs)) {
    throw "Export finished but $OutputAbs was not created. See BuildLog.txt."
}

$exe = Get-Item $OutputAbs
if ($exe.Length -lt 1MB) {
    throw "Export produced an unexpectedly small file ($($exe.Length) bytes). See BuildLog.txt."
}

Write-Host ""
Write-Host ("EMBERFALL WINDOWS BUILD COMPLETED: {0} ({1:N1} MB)" -f $exe.FullName, ($exe.Length / 1MB)) -ForegroundColor Green
Write-Host "Run it directly on Windows x64. Saves/settings live in %APPDATA%\Godot\app_userdata\Emberfall - The Last Railway\."
