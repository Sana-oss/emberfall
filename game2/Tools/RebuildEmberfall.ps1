$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
$LogPath = Join-Path $Root "BuildLog.txt"

$GodotCmd = Get-Command godot -ErrorAction SilentlyContinue
if ($GodotCmd) {
    $Godot = $GodotCmd.Source
} else {
    $Godot = (Read-Host "Enter path to Godot 4.8 executable").Trim().Trim('"')
}

if (Test-Path $LogPath) {
    Remove-Item $LogPath -Force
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

function Run-Python {
    param([string]$Stage, [string[]]$Arguments)
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host $Stage -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Cyan

    $PythonCmd = Get-Command python -ErrorAction SilentlyContinue
    if (-not $PythonCmd) {
        $PythonCmd = Get-Command py -ErrorAction SilentlyContinue
    }
    if (-not $PythonCmd) {
        throw "$Stage failed: Python 3 not found on PATH. Install Python 3 to regenerate audio."
    }

    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $out = & $PythonCmd.Source @Arguments 2>&1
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

Run-Godot "STEP 1 - GENERATING PNG ARTWORK" @("--headless", "--path", $Root, "--script", "res://Tools/CreateAssets.gd")
Run-Python "STEP 2 - GENERATING CHIPTUNE MUSIC & SFX" @((Join-Path $Root "Tools\generate_audio.py"))
Run-Godot "STEP 3 - IMPORTING PROJECT ASSETS" @("--headless", "--path", $Root, "--import")
Run-Godot "STEP 4 - GENERATING WORLD & ANIMATIONS" @("--headless", "--path", $Root, "--script", "res://Tools/CreateWorld.gd")
Run-Godot "STEP 5 - ASSEMBLING PLAYABLE SCENE" @("--headless", "--path", $Root, "--script", "res://Tools/AssembleGame.gd")
Run-Godot "STEP 6 - VALIDATING PROJECT STRUCTURE" @("--headless", "--path", $Root, "--script", "res://Tools/ValidateGame.gd")
Write-Host ""
Write-Host "EMBERFALL BUILD COMPLETED: $Root" -ForegroundColor Green

