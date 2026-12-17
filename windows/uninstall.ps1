<#
.SYNOPSIS
    Uninstalls iTerm-W11 (does not uninstall PowerShell 7 or WSL/Ubuntu).
    - Deletes the iTerm-W11 app, its shortcuts and its right-click menu entry.
    - If you used -UseSystemTerminal: restores the original Windows Terminal settings.json.
    - Removes the iTerm-W11 line from your PowerShell profile (if it was added).
    - Inside WSL (unless -KeepWSL): restores your previous .zshrc (if any) and deletes
      ~/.iterm-w11 (utilities and saved SSH machines).
    Exit codes: 0 = done · 2 = the app is open (close it and try again).
#>
param([string]$Distro = 'Ubuntu', [switch]$KeepWSL)
$ErrorActionPreference = 'Stop'
$env:WSL_UTF8 = '1'

# The separate app
$appHome = Join-Path $env:LOCALAPPDATA 'Programs\iTerm-W11'
if (Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($appHome, [StringComparison]::OrdinalIgnoreCase) }) {
    Write-Host '[x] Close the iTerm-W11 app before uninstalling.' -ForegroundColor Red
    exit 2
}
$links = @(Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\iTerm-W11.lnk')
$desktop = [Environment]::GetFolderPath('Desktop')
if ($desktop) { $links += Join-Path $desktop 'iTerm-W11.lnk' }
foreach ($lnk in $links) {
    if (Test-Path $lnk) { Remove-Item $lnk -Force; Write-Host "[ok] deleted $lnk" }
}
# "Open in iTerm-W11" in the Explorer right-click menu
foreach ($k in 'Directory\shell\iTerm-W11', 'Directory\Background\shell\iTerm-W11', 'Drive\shell\iTerm-W11',
              'Directory\shell\iTerm-W11-PowerShell', 'Directory\Background\shell\iTerm-W11-PowerShell', 'Drive\shell\iTerm-W11-PowerShell') {
    $key = "HKCU:\Software\Classes\$k"
    if (Test-Path $key) { Remove-Item $key -Recurse -Force; Write-Host "[ok] deleted the right-click menu entry ($k)" }
}
$appDir = Join-Path $appHome 'app'
if (Test-Path $appDir) { Remove-Item $appDir -Recurse -Force; Write-Host "[ok] deleted the app ($appDir)" }
foreach ($f in 'version.txt', 'iterm-w11.ico') { Remove-Item (Join-Path $appHome $f) -Force -ErrorAction SilentlyContinue }
if ((Test-Path $appHome) -and -not (Get-ChildItem $appHome -Force)) { Remove-Item $appHome -Force }

# Only if -UseSystemTerminal was used (otherwise there are no backups and nothing is touched)
Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages') -Directory -Filter 'Microsoft.WindowsTerminal*_8wekyb3d8bbwe' -ErrorAction SilentlyContinue |
    ForEach-Object { Join-Path $_.FullName 'LocalState' } |
    ForEach-Object {
        $orig = Join-Path $_ 'settings.json.itw-original'
        if (-not (Test-Path $orig)) {
            $orig = Get-ChildItem $_ -Filter 'settings.json.itw-backup-*' -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -First 1 -ExpandProperty FullName
        }
        if ($orig) {
            Copy-Item $orig (Join-Path $_ 'settings.json') -Force
            Remove-Item (Join-Path $_ 'settings.json.itw-original') -ErrorAction SilentlyContinue
            Write-Host "[ok] Windows Terminal restored ($(Split-Path $orig -Leaf))"
        }
    }

$docs = [Environment]::GetFolderPath('MyDocuments')
foreach ($p in @($(if ($docs) { Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1' }))) {
    if ((Test-Path $p) -and (Select-String -Path $p -SimpleMatch 'iTerm-W11' -Quiet)) {
        (Get-Content $p) | Where-Object { $_ -notmatch 'iTerm-W11' } | Set-Content $p
        Write-Host "[ok] cleaned $p"
    }
}
Remove-Item "$HOME\.iterm-w11" -Recurse -Force -ErrorAction SilentlyContinue

if (-not $KeepWSL) {
    $ErrorActionPreference = 'Continue'   # PS 5.1: stderr from wsl.exe must not be fatal
    & wsl.exe -d $Distro -e bash -c 'b=$(ls -1 ~/.zshrc.pre-iterm-w11-* 2>/dev/null | head -n1); if [ -n "$b" ]; then cp "$b" ~/.zshrc; echo "[ok] .zshrc restored"; fi; rm -rf ~/.iterm-w11; echo "[ok] ~/.iterm-w11 deleted inside WSL"'
}
Write-Host 'Done. (Oh My Zsh stays installed inside WSL: to remove it, run "uninstall_oh_my_zsh" in zsh.)'
exit 0
