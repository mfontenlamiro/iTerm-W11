#Requires -Version 5.1
<#
.SYNOPSIS
    iTerm-W11 — el combo clásico iTerm2 + Oh My Zsh, para Windows 11.

.DESCRIPTION
    1. Instala PowerShell 7, Oh My Posh, fzf y zoxide (winget).
    2. Instala la fuente MesloLGS NF (la recomendada por Powerlevel10k).
    3. Instala WSL2 + Ubuntu y, dentro, zsh + Oh My Zsh + Powerlevel10k + plugins
       + las utilidades estilo iTerm2 (imgcat, it2copy, it2dl, it2ul, ...).
    4. Instala la APP iTerm-W11: una copia portable e independiente de Windows Terminal,
       con su propio icono, accesos directos y configuración tipo iTerm2
       (Hotkey Window, paneles, broadcast input, marcas, temas, atajos...).
       El Windows Terminal de Windows y tu perfil de PowerShell NO se tocan
       (igual que en macOS, donde Terminal.app sigue estando e iTerm2 va aparte).
       Con -UseSystemTerminal, en cambio, se configura el Windows Terminal del sistema.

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
    [switch]$SkipPowerShellProfile,
    [switch]$UseSystemTerminal,           # modificar el Windows Terminal del sistema en vez de instalar la app aparte
    [switch]$NoDesktopShortcut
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
    if ($UseSystemTerminal) { Install-WingetPackage 'Microsoft.WindowsTerminal' 'Windows Terminal' }
    Install-WingetPackage 'Microsoft.PowerShell'      'PowerShell 7'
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
# 4. La app iTerm-W11 (Windows Terminal portable e independiente, configurado como iTerm2)
# --------------------------------------------------------------------------------------------
$pwsh = Get-Command pwsh.exe -ErrorAction SilentlyContinue
if (-not $pwsh -and (Test-Path "$env:ProgramFiles\PowerShell\7\pwsh.exe")) {
    $pwsh = Get-Item "$env:ProgramFiles\PowerShell\7\pwsh.exe"
}
$pwshPath = $null
if ($pwsh -is [System.Management.Automation.CommandInfo]) { $pwshPath = $pwsh.Source }
elseif ($pwsh) { $pwshPath = $pwsh.FullName }

$AppHome     = Join-Path $env:LOCALAPPDATA 'Programs\iTerm-W11'
$AppDir      = Join-Path $AppHome 'app'
$AppExe      = Join-Path $AppDir 'WindowsTerminal.exe'
$AppSettings = Join-Path $AppDir 'settings\settings.json'   # modo portable: la config vive junto al .exe
$PsProfileScript = Join-Path $ItwHome 'powershell-profile.ps1'

function Install-ItwApp {
    Write-Step 'Instalando la app iTerm-W11 (independiente del Windows Terminal de Windows)'
    $arch = 'x64'
    if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') { $arch = 'arm64' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # Última versión publicada de Windows Terminal (zip portable oficial de Microsoft)
    $version = $null; $url = $null
    try {
        $rel = Invoke-RestMethod -UseBasicParsing -Uri 'https://api.github.com/repos/microsoft/terminal/releases/latest' -Headers @{ 'User-Agent' = 'iTerm-W11' }
        $asset = $rel.assets | Where-Object { $_.name -match "^Microsoft\.WindowsTerminal_[\d\.]+_$arch\.zip$" } | Select-Object -First 1
        if ($asset) { $url = $asset.browser_download_url; $version = $rel.tag_name }
    } catch {
        Write-Note "No pude consultar la última versión ($($_.Exception.Message)). Uso una versión conocida."
    }
    if (-not $url) {
        $version = 'v1.22.11141.0'
        $url = "https://github.com/microsoft/terminal/releases/download/$version/Microsoft.WindowsTerminal_1.22.11141.0_$arch.zip"
    }

    $verFile = Join-Path $AppHome 'version.txt'
    if ((Test-Path $AppExe) -and (Test-Path $verFile) -and ((Get-Content $verFile -Raw).Trim() -eq $version)) {
        Write-Ok "ya está instalada ($version)"
        return
    }
    $running = @(Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($AppDir, [StringComparison]::OrdinalIgnoreCase) })
    if ($running.Count -gt 0 -and (Test-Path $AppExe)) {
        Write-Note "Hay una versión nueva ($version), pero la app iTerm-W11 está abierta. Ciérrala y vuelve a ejecutar el instalador para actualizarla."
        return
    }

    Write-Host "    descargando Windows Terminal $version ($arch)..."
    $tmp = Join-Path $env:TEMP ('itw-app-' + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zip = Join-Path $tmp 'wt.zip'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
        Expand-Archive -Path $zip -DestinationPath $tmp
        $exe = Get-ChildItem $tmp -Recurse -Filter 'WindowsTerminal.exe' | Select-Object -First 1
        if (-not $exe) { throw 'El zip descargado no contiene WindowsTerminal.exe' }

        New-Item -ItemType Directory -Force -Path $AppHome | Out-Null
        # Conservar tu configuración al actualizar
        $settingsDir = Join-Path $AppDir 'settings'
        $savedSettings = Join-Path $tmp 'settings-saved'
        if (Test-Path $settingsDir) { Move-Item $settingsDir $savedSettings }
        if (Test-Path $AppDir) { Remove-Item $AppDir -Recurse -Force }
        Move-Item $exe.Directory.FullName $AppDir
        if (Test-Path $savedSettings) { Move-Item $savedSettings $settingsDir }
        New-Item -ItemType File -Force -Path (Join-Path $AppDir '.portable') | Out-Null   # modo portable
        Set-Content -Path $verFile -Value $version
    } finally {
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Ok "Windows Terminal $version en $AppDir"
}

function New-ItwShortcut([string]$Path) {
    $ws = New-Object -ComObject WScript.Shell
    $lnk = $ws.CreateShortcut($Path)
    $lnk.TargetPath = $AppExe
    $lnk.WorkingDirectory = $HOME
    $lnk.IconLocation = (Join-Path $AppHome 'iterm-w11.ico') + ',0'
    $lnk.Description = 'iTerm-W11 - iTerm2 + Oh My Zsh para Windows 11'
    $lnk.Save()
}

if (-not $SkipTerminal) {
    if (-not $pwshPath) {
        Write-Note 'Hace falta PowerShell 7 (pwsh) para escribir la configuración. Instálalo y vuelve a ejecutar.'
    } else {
        if (-not $SkipPowerShellProfile) {
            Copy-Item (Join-Path $Root 'windows\powershell-profile.ps1') $PsProfileScript -Force
        }
        $cfgArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Root 'windows\configure-terminal.ps1'),
                     '-Distro', $Distro, '-ColorScheme', $ColorScheme)
        if ($AllSchemes) { $cfgArgs += '-AllSchemes' }

        if ($UseSystemTerminal) {
            Write-Step 'Configurando el Windows Terminal del sistema como iTerm2'
            Invoke-Native { & $pwshPath @cfgArgs }
        } else {
            Install-ItwApp
            Copy-Item (Join-Path $Root 'assets\iterm-w11.ico') (Join-Path $AppHome 'iterm-w11.ico') -Force
            Write-Step 'Configurando la app iTerm-W11'
            # Hotkey: Alt+º (la tecla a la izquierda del 1), para no chocar con Win+º del Terminal de Windows
            $cfgArgs += @('-SettingsPath', $AppSettings, '-Standalone', '-HotkeyKeys', 'alt+sc(41)')
            if (-not $SkipPowerShellProfile) { $cfgArgs += @('-PowerShellProfileScript', $PsProfileScript) }
            Invoke-Native { & $pwshPath @cfgArgs }

            $startMenu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\iTerm-W11.lnk'
            New-ItwShortcut $startMenu
            Write-Ok 'Acceso directo en el menú Inicio: iTerm-W11'
            $desktop = [Environment]::GetFolderPath('Desktop')
            if (-not $NoDesktopShortcut -and $desktop) {
                New-ItwShortcut (Join-Path $desktop 'iTerm-W11.lnk')
                Write-Ok 'Acceso directo en el escritorio: iTerm-W11'
            }
        }
        if ($LASTEXITCODE -ne 0) { Write-Note 'La configuración del terminal no terminó bien (revisa el mensaje de arriba).' }
    }
}

# Menú "SSH Machines" de la app (lo genera el comando `machines` dentro de WSL)
if (-not $SkipWSL -and -not $SkipTerminal) {
    Invoke-Native { & wsl.exe -d $Distro -e bash -lc '~/.iterm-w11/bin/machines sync' 2>$null | Out-Null }
    if ($LASTEXITCODE -eq 0) { Write-Ok 'Menú "SSH Machines" listo (Ctrl+Shift+O = Quick connect)' }
}

# Sólo en modo -UseSystemTerminal: añadir el estilo al perfil de PowerShell 7 del usuario.
# (En la app independiente el perfil "PowerShell (Oh My Posh)" lo carga por su cuenta.)
if ($UseSystemTerminal -and -not $SkipPowerShellProfile -and $pwshPath) {
    Write-Step 'Configurando tu perfil de PowerShell 7 (Oh My Posh + PSReadLine)'
    $profilePath = "$(Invoke-Native { & $pwshPath -NoProfile -Command '$PROFILE.CurrentUserCurrentHost' })".Trim()
    New-Item -ItemType Directory -Force -Path (Split-Path $profilePath) | Out-Null
    $line = '. "$HOME\.iterm-w11\powershell-profile.ps1"  # iTerm-W11'
    if (-not (Test-Path $profilePath) -or -not (Select-String -Path $profilePath -SimpleMatch 'iTerm-W11' -Quiet)) {
        Add-Content -Path $profilePath -Value "`n$line" -Encoding UTF8
    }
    Write-Ok "Perfil: $profilePath"
}

Write-Host ''
if ($UseSystemTerminal) {
    Write-Host '  Listo! Abre Windows Terminal (o pulsa Win+º para la Hotkey Window).' -ForegroundColor Green
} else {
    Write-Host '  Listo! Abre "iTerm-W11" desde el menú Inicio o el escritorio.' -ForegroundColor Green
    Write-Host '  Con la app abierta, Alt+º (tecla a la izquierda del 1) despliega la Hotkey Window.' -ForegroundColor Green
}
Write-Host '  La primera vez, Powerlevel10k lanzará su asistente de configuración (p10k configure).' -ForegroundColor Green
Write-Host '  Dentro de zsh, escribe "itw help" para ver las utilidades estilo iTerm2.' -ForegroundColor Green
Write-Host ''
Write-Host "  (Registro de la instalación: $LogFile)" -ForegroundColor DarkGray
try { Stop-Transcript | Out-Null } catch { }
