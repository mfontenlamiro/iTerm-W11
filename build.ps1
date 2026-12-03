#Requires -Version 5.1
<#
.SYNOPSIS
    Builds the iTerm-W11 Windows installer on your PC: dist\iTerm-W11-Setup-<version>.exe

.DESCRIPTION
    1. Finds NSIS (makensis.exe); if it is missing, installs it with winget (NSIS.NSIS).
    2. Compiles installer\iTerm-W11.nsi.
    3. Opens Explorer with the generated .exe selected.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\build.ps1
#>
[CmdletBinding()]
param([switch]$NoOpen)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot

function Find-Makensis {
    $cmd = Get-Command makensis.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($dir in @(${env:ProgramFiles(x86)}, $env:ProgramFiles, (Join-Path $env:LOCALAPPDATA 'Programs'))) {
        if (-not $dir) { continue }
        $p = Join-Path $dir 'NSIS\makensis.exe'
        if (Test-Path $p) { return $p }
    }
    return $null
}

Write-Host "`n==> iTerm-W11 installer build" -ForegroundColor Cyan

$makensis = Find-Makensis
if (-not $makensis) {
    Write-Host '    NSIS not found: installing it with winget...'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget was not found. Install NSIS from https://nsis.sourceforge.io/Download and run this script again.'
    }
    $ErrorActionPreference = 'Continue'   # PS 5.1: winget's stderr must not be fatal
    & winget install --id NSIS.NSIS --exact --silent --source winget --accept-package-agreements --accept-source-agreements | Out-Host
    $ErrorActionPreference = 'Stop'
    $makensis = Find-Makensis
    if (-not $makensis) { throw 'NSIS was installed but makensis.exe was not found. Open a new PowerShell window and run this script again.' }
}
Write-Host "    [ok] NSIS: $makensis" -ForegroundColor Green

$version = (Get-Content (Join-Path $Root 'VERSION') -Raw).Trim()
$dist = Join-Path $Root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$exe = Join-Path $dist "iTerm-W11-Setup-$version.exe"
if (Test-Path $exe) { Remove-Item $exe -Force }

Write-Host "    compiling iTerm-W11 $version..."
Push-Location (Join-Path $Root 'installer')
try {
    $ErrorActionPreference = 'Continue'
    & $makensis -V2 'iTerm-W11.nsi' | Out-Host
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
} finally {
    Pop-Location
}
if ($code -ne 0 -or -not (Test-Path $exe)) { throw "makensis failed (code $code). See the messages above." }

$size = [math]::Round((Get-Item $exe).Length / 1KB)
$hash = (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()
Write-Host ''
Write-Host "    [ok] $exe ($size KB)" -ForegroundColor Green
Write-Host "         SHA-256: $hash" -ForegroundColor DarkGray
Write-Host ''
if (-not $NoOpen) { Start-Process explorer.exe "/select,`"$exe`"" }
