<#
.SYNOPSIS
    Deshace la configuración de iTerm-W11 (no desinstala apps ni WSL).
    - Restaura la última copia de settings.json de Windows Terminal.
    - Quita la línea de iTerm-W11 del perfil de PowerShell.
    - En WSL: restaura tu .zshrc anterior (si existía) y borra ~/.iterm-w11.
#>
param([string]$Distro = 'Ubuntu', [switch]$KeepWSL)
$ErrorActionPreference = 'Stop'
$env:WSL_UTF8 = '1'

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
            Write-Host "[ok] Windows Terminal restaurado ($(Split-Path $orig -Leaf))"
        }
    }

foreach ($p in @("$HOME\Documents\PowerShell\Microsoft.PowerShell_profile.ps1")) {
    if (Test-Path $p) {
        (Get-Content $p) | Where-Object { $_ -notmatch 'iTerm-W11' } | Set-Content $p
        Write-Host "[ok] limpiado $p"
    }
}
Remove-Item "$HOME\.iterm-w11" -Recurse -Force -ErrorAction SilentlyContinue

if (-not $KeepWSL) {
    $ErrorActionPreference = 'Continue'   # PS 5.1: el stderr de wsl.exe no debe ser fatal
    & wsl.exe -d $Distro -e bash -c 'b=$(ls -1 ~/.zshrc.pre-iterm-w11-* 2>/dev/null | head -n1); if [ -n "$b" ]; then cp "$b" ~/.zshrc; echo "[ok] .zshrc restaurado"; fi; rm -rf ~/.iterm-w11'
}
Write-Host 'Hecho. (Oh My Zsh sigue instalado: para quitarlo, ejecuta "uninstall_oh_my_zsh" dentro de zsh.)'
