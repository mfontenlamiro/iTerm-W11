#Requires -Version 5.1
<#
.SYNOPSIS
    iTerm-W11 — el combo clásico iTerm2 + Oh My Zsh, para Windows 11.

.DESCRIPTION
    1. Instala Windows Terminal, PowerShell 7, Git, Oh My Posh, fzf y zoxide (winget).
    2. Instala la fuente MesloLGS NF (la recomendada por Powerlevel10k).
    3. Instala WSL2 + Ubuntu y, dentro, zsh + Oh My Zsh + Powerlevel10k + plugins
       + las utilidades estilo iTerm2 (imgcat, it2copy, it2dl, it2ul, ...).
    4. Configura Windows Terminal para que se comporte como iTerm2
       (Hotkey Window, paneles, broadcast input, marcas, temas, atajos...).
    5. (Opcional) Perfil de PowerShell con Oh My Posh, para las pestañas nativas.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install.ps1

.EXAMPLE
    .\install.ps1 -ColorScheme Dracula -AllSchemes
#>
[CmdletBinding()]
param(
    [string]$Distro = 'Ubuntu',
    [string]$ColorScheme = 'iTerm2 Default',
    [switch]$AllSchemes,
    [switch]$SkipPackages,
    [switch]$SkipFonts,
    [switch]$SkipWSL,
    [switch]$SkipTerminal,
    [switch]$SkipPowerShellProfile
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$env:WSL_UTF8 = '1'   # que wsl.exe devuelva UTF-8 en vez de UTF-16
$ItwHome = Join-Path $HOME '.iterm-w11'
New-Item -ItemType Directory -Force -Path $ItwHome | Out-Null
$LogFile = Join-Path $ItwHome 'install.log'
try { Start-Transcript -Path $LogFile -Force | Out-Null } catch { }

function Write-Step([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Write-Ok([string]$m)   { Write-Host "    [ok] $m" -ForegroundColor Green }
function Write-Note([string]$m) { Write-Host "    [!]  $m" -ForegroundColor Yellow }

# Windows PowerShell 5.1 convierte en ERROR FATAL cualquier texto que un programa externo
# escriba en stderr cuando $ErrorActionPreference = 'Stop' (aunque se redirija con 2>$null).
# Por eso todas las llamadas a wsl.exe / winget / pwsh pasan por aquí.
function Invoke-Native([scriptblock]$Block) {
    $ErrorActionPreference = 'Continue'
    & $Block
}

function Update-SessionPath {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
                [Environment]::GetEnvironmentVariable('Path', 'User')
}

Write-Host ''
Write-Host '   iTerm-W11  ·  iTerm2 + Oh My Zsh  ->  Windows 11' -ForegroundColor Magenta
Write-Host '   ------------------------------------------------' -ForegroundColor Magenta

if ([Environment]::OSVersion.Version.Build -lt 22000) {
    Write-Note 'Esto está pensado para Windows 11 (build 22000+). Puede funcionar en Windows 10 21H2+, pero no está probado.'
}

# --------------------------------------------------------------------------------------------
# 1. Paquetes de Windows
# --------------------------------------------------------------------------------------------
function Install-WingetPackage([string]$Id, [string]$Label) {
    $null = Invoke-Native { & winget list --id $Id --exact --accept-source-agreements 2>$null }
    if ($LASTEXITCODE -eq 0) { Write-Ok "$Label ya está instalado"; return }
    Write-Host "    instalando $Label..."
    Invoke-Native { & winget install --id $Id --exact --silent --source winget `
        --accept-package-agreements --accept-source-agreements | Out-Host }
    if ($LASTEXITCODE -eq 0) { Write-Ok "$Label instalado" }
    else { Write-Note "No se pudo instalar $Label (winget código $LASTEXITCODE). Continúo." }
}

if (-not $SkipPackages) {
    Write-Step 'Instalando aplicaciones de Windows (winget)'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'No encuentro winget. Instala/actualiza "App Installer" desde Microsoft Store y vuelve a ejecutar.'
    }
    Install-WingetPackage 'Microsoft.WindowsTerminal' 'Windows Terminal'
    Install-WingetPackage 'Microsoft.PowerShell'      'PowerShell 7'
    Install-WingetPackage 'Git.Git'                   'Git for Windows'
    if (-not $SkipPowerShellProfile) {
        Install-WingetPackage 'JanDeDobbeleer.OhMyPosh' 'Oh My Posh'
        Install-WingetPackage 'junegunn.fzf'            'fzf'
        Install-WingetPackage 'ajeetdsouza.zoxide'      'zoxide'
    }
    Update-SessionPath
}

# --------------------------------------------------------------------------------------------
# 2. Fuente MesloLGS NF (Nerd Font parcheada para Powerlevel10k)
# --------------------------------------------------------------------------------------------
if (-not $SkipFonts) {
    Write-Step 'Instalando la fuente MesloLGS NF'
    $fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $regKey  = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    New-Item -ItemType Directory -Force -Path $fontDir | Out-Null
    if (-not (Test-Path $regKey)) { New-Item -Path $regKey -Force | Out-Null }
    $base = 'https://github.com/romkatv/powerlevel10k-media/raw/master'
    foreach ($style in 'Regular', 'Bold', 'Italic', 'Bold Italic') {
        $file = "MesloLGS NF $style.ttf"
        $dest = Join-Path $fontDir $file
        if (-not (Test-Path $dest)) {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -UseBasicParsing -Uri "$base/$([uri]::EscapeDataString($file))" -OutFile $dest
        }
        Set-ItemProperty -Path $regKey -Name "MesloLGS NF $style (TrueType)" -Value $dest
        Write-Ok $file
    }
}

# --------------------------------------------------------------------------------------------
# 3. WSL2 + Ubuntu + zsh + Oh My Zsh
# --------------------------------------------------------------------------------------------
function Get-WslDistros {
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) { return @() }
    $out = Invoke-Native { & wsl.exe --list --quiet 2>$null }
    if ($LASTEXITCODE -ne 0) { return @() }
    @($out | ForEach-Object { ($_ -replace "`0", '').Trim() } | Where-Object { $_ })
}

function Test-WslDistroReady([string]$Name) {
    $null = Invoke-Native { & wsl.exe -d $Name -e true 2>$null }
    return ($LASTEXITCODE -eq 0)
}

if (-not $SkipWSL) {
    Write-Step "Preparando WSL2 + $Distro"
    if (-not (Test-WslDistroReady $Distro)) {
        Write-Host ''
        Write-Host "    Vamos a instalar/abrir $Distro por primera vez:" -ForegroundColor White
        Write-Host '    1) Si aparece un aviso de administrador (UAC), acéptalo.' -ForegroundColor White
        Write-Host '    2) Cuando Ubuntu lo pida, crea tu usuario y contraseña de Linux.' -ForegroundColor White
        Write-Host "    3) Cuando veas el prompt de Linux, escribe 'exit' para continuar." -ForegroundColor White
        Write-Host '    (Si en cambio pide REINICIAR Windows: reinicia y vuelve a ejecutar este instalador.)' -ForegroundColor White
        Write-Host ''
        if ((Get-WslDistros) -notcontains $Distro) {
            # Método estándar de Microsoft: instala la distro y lanza su primer arranque aquí mismo.
            # (No usar --no-launch: en algunas versiones deja la distro sin registrar -> WSL_E_DISTRO_NOT_FOUND)
            Invoke-Native { & wsl.exe --install -d $Distro }
            if ((Get-WslDistros) -notcontains $Distro -and -not (Test-WslDistroReady $Distro)) {
                # Si hacía falta ser administrador y wsl.exe no se elevó solo, lo hacemos en otra ventana
                Write-Host "    Reintentando como administrador (se abrirá otra ventana; crea ahí tu usuario y escribe 'exit')..."
                Start-Process wsl.exe -ArgumentList @('--install', '-d', $Distro) -Verb RunAs -Wait
            }
        } else {
            Invoke-Native { & wsl.exe -d $Distro }
        }
        if (-not (Test-WslDistroReady $Distro)) {
            # Distribuciones antiguas (appx) se registran con su lanzador: ubuntu.exe, ubuntu2404.exe...
            $launcher = ($Distro.ToLower() -replace '[^a-z0-9]', '') + '.exe'
            if (Get-Command $launcher -ErrorAction SilentlyContinue) { Invoke-Native { & $launcher } }
        }
        if (-not (Test-WslDistroReady $Distro)) {
            Write-Note "Todavía no puedo arrancar $Distro. Casi siempre es porque falta REINICIAR Windows tras instalar WSL."
            Write-Note 'Reinicia el PC y vuelve a ejecutar el mismo comando de instalación (lo ya hecho se salta).'
            Write-Note "Si después de reiniciar sigue fallando, ejecuta a mano:  wsl --install -d $Distro"
            try { Stop-Transcript | Out-Null } catch { }
            exit 1
        }
    }
    Write-Ok "$Distro está listo"

    if ("$(Invoke-Native { & wsl.exe -d $Distro -e id -u 2>$null })".Trim() -eq '0') {
        Write-Note "El usuario por defecto de $Distro es root. Funciona, pero lo recomendable es un usuario normal."
    }

    Write-Step 'Instalando zsh + Oh My Zsh + Powerlevel10k dentro de WSL (puede pedir tu contraseña de Linux)'
    $repoWsl = "$(Invoke-Native { & wsl.exe -d $Distro -e wslpath -a ($Root -replace '\\', '/') })".Trim()
    # Quitamos posibles CRLF (por si el repo se clonó con core.autocrlf=true)
    Invoke-Native { & wsl.exe -d $Distro -e bash -c "sed 's/\r$//' '$repoWsl/wsl/setup-zsh.sh' > /tmp/itw-setup.sh && bash /tmp/itw-setup.sh '$repoWsl'" }
    if ($LASTEXITCODE -ne 0) { throw "La configuración dentro de WSL falló (código $LASTEXITCODE)." }
    Write-Ok 'zsh configurado'
}

# --------------------------------------------------------------------------------------------
# 4. Windows Terminal "a lo iTerm2"
# --------------------------------------------------------------------------------------------
$pwsh = Get-Command pwsh.exe -ErrorAction SilentlyContinue
if (-not $pwsh -and (Test-Path "$env:ProgramFiles\PowerShell\7\pwsh.exe")) {
    $pwsh = Get-Item "$env:ProgramFiles\PowerShell\7\pwsh.exe"
}
$pwshPath = $null
if ($pwsh -is [System.Management.Automation.CommandInfo]) { $pwshPath = $pwsh.Source }
elseif ($pwsh) { $pwshPath = $pwsh.FullName }

if (-not $SkipTerminal) {
    Write-Step 'Configurando Windows Terminal como iTerm2'
    if (-not $pwshPath) {
        Write-Note 'Hace falta PowerShell 7 (pwsh) para editar settings.json. Instálalo y ejecuta windows\configure-terminal.ps1.'
    } else {
        $cfgArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Root 'windows\configure-terminal.ps1'),
                  '-Distro', $Distro, '-ColorScheme', $ColorScheme)
        if ($AllSchemes) { $cfgArgs += '-AllSchemes' }
        Invoke-Native { & $pwshPath @cfgArgs }
        if ($LASTEXITCODE -ne 0) { Write-Note 'La configuración de Windows Terminal no terminó bien (revisa el mensaje de arriba).' }
    }
}

# --------------------------------------------------------------------------------------------
# 5. Perfil de PowerShell (pestañas nativas de Windows con un prompt tipo Powerlevel10k)
# --------------------------------------------------------------------------------------------
if (-not $SkipPowerShellProfile -and $pwshPath) {
    Write-Step 'Configurando el perfil de PowerShell 7 (Oh My Posh + PSReadLine)'
    New-Item -ItemType Directory -Force -Path $ItwHome | Out-Null
    Copy-Item (Join-Path $Root 'windows\powershell-profile.ps1') (Join-Path $ItwHome 'powershell-profile.ps1') -Force
    $profilePath = "$(Invoke-Native { & $pwshPath -NoProfile -Command '$PROFILE.CurrentUserCurrentHost' })".Trim()
    New-Item -ItemType Directory -Force -Path (Split-Path $profilePath) | Out-Null
    $line = '. "$HOME\.iterm-w11\powershell-profile.ps1"  # iTerm-W11'
    if (-not (Test-Path $profilePath) -or -not (Select-String -Path $profilePath -SimpleMatch 'iTerm-W11' -Quiet)) {
        Add-Content -Path $profilePath -Value "`n$line" -Encoding UTF8
    }
    Write-Ok "Perfil: $profilePath"
}

Write-Host ''
Write-Host '  Listo! Abre Windows Terminal (o pulsa Win+` para la Hotkey Window).' -ForegroundColor Green
Write-Host '  La primera vez, Powerlevel10k lanzará su asistente de configuración (p10k configure).' -ForegroundColor Green
Write-Host '  Dentro de zsh, escribe "itw help" para ver las utilidades estilo iTerm2.' -ForegroundColor Green
Write-Host ''
Write-Host "  (Registro de la instalación: $LogFile)" -ForegroundColor DarkGray
try { Stop-Transcript | Out-Null } catch { }
