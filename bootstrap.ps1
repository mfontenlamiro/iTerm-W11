# iTerm-W11 — instalación en una línea:
#   irm https://raw.githubusercontent.com/mfontenlamiro/iTerm-W11/HEAD/bootstrap.ps1 | iex
# No necesita git: descarga el repositorio como .zip (rama por defecto, o $env:ITW_BRANCH).
$ErrorActionPreference = 'Stop'
$ref = if ($env:ITW_BRANCH) { "refs/heads/$env:ITW_BRANCH" } else { 'HEAD' }
$dest = Join-Path $HOME '.iterm-w11\repo'
$zip = Join-Path $env:TEMP 'iterm-w11.zip'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Write-Host 'Descargando iTerm-W11...' -ForegroundColor Cyan
Invoke-WebRequest -UseBasicParsing "https://github.com/mfontenlamiro/iTerm-W11/archive/$ref.zip" -OutFile $zip
Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
$tmp = Join-Path $env:TEMP ('iterm-w11-' + [guid]::NewGuid())
Expand-Archive $zip -DestinationPath $tmp
New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
Move-Item (Get-ChildItem $tmp -Directory | Select-Object -First 1).FullName $dest
Remove-Item $tmp, $zip -Recurse -Force -ErrorAction SilentlyContinue
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dest 'install.ps1') @args
