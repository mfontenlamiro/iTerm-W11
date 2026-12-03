#Requires -Version 7.0
<#
.SYNOPSIS
    Configura Windows Terminal para que se comporte como iTerm2.

.DESCRIPTION
    Fusiona (sin borrar lo tuyo) en settings.json:
      - Perfil "zsh (Oh My Zsh)" para WSL, por defecto, con MesloLGS NF.
      - Si MSYS2 está instalado: perfil "MSYS2 UCRT64" (la misma consola que
        abre el acceso directo UCRT64, pero dentro de la app).
      - Esquemas de color (iTerm2 Default, Dracula, Tokyo Night, Catppuccin Mocha
        y, con -AllSchemes, los ~450 de iTerm2-Color-Schemes).
      - Hotkey Window (Quake), paneles con el directorio actual, Broadcast Input,
        saltar entre marcas de prompt, historial de comandos, etc.
    Antes de tocar nada guarda una copia: settings.json.itw-backup-AAAAMMDD-HHMMSS

    Se puede volver a ejecutar las veces que quieras (es idempotente).

    Con -SettingsPath configura sólo ese settings.json (el de la app independiente
    iTerm-W11) y NO toca el Windows Terminal del sistema.
#>
[CmdletBinding()]
param(
    [string]$Distro = 'Ubuntu',
    [string]$ColorScheme = 'iTerm2 Default',
    [string]$ProfileName = 'zsh (Oh My Zsh)',
    [string]$FontFace = 'MesloLGS NF',
    [int]$FontSize = 11,
    [switch]$AllSchemes,
    [string]$SettingsPath,                 # settings.json concreto (app independiente)
    [string]$HotkeyKeys = 'win+sc(41)',    # tecla de la Hotkey Window
    [string]$PowerShellProfileScript,      # si se indica: perfil "PowerShell (Oh My Posh)" que carga este script
    [switch]$Standalone,                   # app independiente: sin perfiles automáticos duplicados
    [string]$Background = '#181818',       # fondo sólido de todas las pestañas (el de Claude Code); '' = el del esquema
    [ValidateSet('', 'tabs', 'new')]
    [string]$WindowMode = '',              # 'tabs' = abrir como pestaña en la ventana abierta · 'new' = ventana nueva · '' = no tocar
    [string]$Msys2Root                     # carpeta de MSYS2 (por defecto se busca: C:\msys64, scoop...); 'none' = sin pestaña MSYS2
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
$ProfileGuid = '{6f3c2b1e-8d4a-4f0e-9c7b-2a1d5e9f0c11}'
$PwshGuid    = '{6f3c2b1e-8d4a-4f0e-9c7b-2a1d5e9f0c12}'
$Msys2Guid   = '{6f3c2b1e-8d4a-4f0e-9c7b-2a1d5e9f0c13}'

# Carpeta de MSYS2 (la que contiene msys2_shell.cmd), o $null si no está instalado
function Find-Msys2 {
    if ($Msys2Root -eq 'none') { return $null }
    $candidates = @($Msys2Root, $env:MSYS2_ROOT, 'C:\msys64', 'C:\tools\msys64',
                    (Join-Path $env:USERPROFILE 'scoop\apps\msys2\current'),
                    (Join-Path $env:LOCALAPPDATA 'Programs\msys64'))
    foreach ($d in $candidates) {
        if ($d -and (Test-Path (Join-Path $d 'msys2_shell.cmd'))) { return (Resolve-Path $d).Path }
    }
    return $null
}

function Set-Prop($Obj, [string]$Name, $Value) {
    if ($Obj.PSObject.Properties[$Name]) { $Obj.$Name = $Value }
    else { $Obj | Add-Member -NotePropertyName $Name -NotePropertyValue $Value }
}
function Get-Prop($Obj, [string]$Name) {
    if ($null -ne $Obj -and $Obj.PSObject.Properties[$Name]) { return $Obj.$Name }
    return $null
}

# ---------------------------------------------------------------- settings.json a modificar
function Get-SettingsPaths {
    if ($SettingsPath) {
        New-Item -ItemType Directory -Force -Path (Split-Path $SettingsPath) | Out-Null
        return @($SettingsPath)
    }
    $paths = @()
    Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages') -Directory -Filter 'Microsoft.WindowsTerminal*_8wekyb3d8bbwe' -ErrorAction SilentlyContinue |
        ForEach-Object {
            $state = Join-Path $_.FullName 'LocalState'
            New-Item -ItemType Directory -Force -Path $state | Out-Null
            $paths += Join-Path $state 'settings.json'
        }
    $unpackaged = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json'
    if (Test-Path $unpackaged) { $paths += $unpackaged }
    return $paths
}

# ---------------------------------------------------------------- esquemas de color
function Get-Schemes {
    $schemes = @()
    Get-ChildItem (Join-Path $Root 'schemes') -Filter *.json | ForEach-Object {
        $schemes += (Get-Content $_.FullName -Raw | ConvertFrom-Json)
    }
    if ($AllSchemes) {
        Write-Host '    downloading iTerm2-Color-Schemes (this may take a while)...'
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ("itw-schemes-" + [guid]::NewGuid())
        New-Item -ItemType Directory -Path $tmp | Out-Null
        try {
            $zip = Join-Path $tmp 'schemes.zip'
            Invoke-WebRequest -Uri 'https://github.com/mbadolato/iTerm2-Color-Schemes/archive/refs/heads/master.zip' -OutFile $zip
            Expand-Archive $zip -DestinationPath $tmp
            Get-ChildItem $tmp -Recurse -Filter *.json | Where-Object { $_.Directory.Name -eq 'windowsterminal' } | ForEach-Object {
                try {
                    $sc = Get-Content $_.FullName -Raw | ConvertFrom-Json
                    if (Get-Prop $sc 'name') { $schemes += $sc }
                } catch { }
            }
        } finally {
            Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    return $schemes
}

# ---------------------------------------------------------------- atajos estilo iTerm2
#   (en Windows, Cmd -> Ctrl+Alt / Ctrl+Shift para no pisar los atajos de la shell)
$OurActions = @(
    @{ id = 'User.itw.hotkeyWindow';  keys = $HotkeyKeys;          command = [ordered]@{ action = 'globalSummon'; name = '_quake'; dropdownDuration = 150; toggleVisibility = $true; monitor = 'toCurrent'; desktop = 'toCurrent' } }  # Hotkey Window (Win+`)
    @{ id = 'User.itw.splitRight';    keys = 'ctrl+alt+d';        command = [ordered]@{ action = 'splitPane'; split = 'right'; splitMode = 'duplicate' } }      # Cmd+D
    @{ id = 'User.itw.splitDown';     keys = 'ctrl+alt+shift+d';  command = [ordered]@{ action = 'splitPane'; split = 'down';  splitMode = 'duplicate' } }      # Cmd+Shift+D
    @{ id = 'User.itw.prevPane';      keys = 'ctrl+alt+[';        command = [ordered]@{ action = 'moveFocus'; direction = 'previousInOrder' } }                 # Cmd+[
    @{ id = 'User.itw.nextPane';      keys = 'ctrl+alt+]';        command = [ordered]@{ action = 'moveFocus'; direction = 'nextInOrder' } }                     # Cmd+]
    @{ id = 'User.itw.zoomPane';      keys = 'ctrl+shift+enter';  command = [ordered]@{ action = 'togglePaneZoom' } }                                           # Cmd+Shift+Enter
    @{ id = 'User.itw.broadcast';     keys = 'ctrl+alt+i';        command = [ordered]@{ action = 'toggleBroadcastInput' } }                                     # Cmd+Alt+I
    @{ id = 'User.itw.prevMark';      keys = 'ctrl+shift+up';     command = [ordered]@{ action = 'scrollToMark'; direction = 'previous' } }                     # Cmd+Shift+Up
    @{ id = 'User.itw.nextMark';      keys = 'ctrl+shift+down';   command = [ordered]@{ action = 'scrollToMark'; direction = 'next' } }                         # Cmd+Shift+Down
    @{ id = 'User.itw.history';       keys = 'ctrl+shift+h';      command = [ordered]@{ action = 'showSuggestions'; source = 'commandHistory'; useCommandline = $true } }  # Cmd+Shift+; / Paste history
    @{ id = 'User.itw.clear';         keys = 'ctrl+shift+k';      command = [ordered]@{ action = 'clearBuffer'; clear = 'all' } }                               # Cmd+K
    @{ id = 'User.itw.export';        keys = 'ctrl+shift+s';      command = [ordered]@{ action = 'exportBuffer' } }                                             # Save contents
)

function Merge-Actions($Settings) {
    $ourKeys = $OurActions | ForEach-Object { $_.keys.ToLower() }
    $ourIds  = $OurActions | ForEach-Object { $_.id }
    $actions = @(Get-Prop $Settings 'actions' | Where-Object { $_ })
    $actions = @($actions | Where-Object {
        $k = Get-Prop $_ 'keys'
        $i = Get-Prop $_ 'id'
        -not (($k -is [string] -and $ourKeys -contains $k.ToLower()) -or ($i -and $ourIds -contains $i))
    })

    $newFormat = $null -ne $Settings.PSObject.Properties['keybindings']
    if ($newFormat) {
        # Formato moderno (WT >= 1.21): "actions" con id + "keybindings" con keys
        $kb = @(Get-Prop $Settings 'keybindings' | Where-Object { $_ })
        $kb = @($kb | Where-Object {
            $k = Get-Prop $_ 'keys'
            -not (($k -is [string] -and $ourKeys -contains $k.ToLower()) -or ($ourIds -contains (Get-Prop $_ 'id')))
        })
        foreach ($a in $OurActions) {
            $actions += [pscustomobject][ordered]@{ command = [pscustomobject]$a.command; id = $a.id }
            $kb      += [pscustomobject][ordered]@{ id = $a.id; keys = $a.keys }
        }
        Set-Prop $Settings 'keybindings' $kb
    } else {
        # Formato clásico: Windows Terminal lo migra solo al abrirse
        foreach ($a in $OurActions) {
            $actions += [pscustomobject][ordered]@{ command = [pscustomobject]$a.command; keys = $a.keys }
        }
    }
    Set-Prop $Settings 'actions' $actions
}

# ---------------------------------------------------------------- perfiles
function Merge-Profiles($Settings, [string]$SchemeName) {
    # Ojo: no usar Get-Prop aquí; PowerShell "desenrolla" los arrays de un solo elemento al devolverlos.
    $profiles = $null
    if ($Settings.PSObject.Properties['profiles']) { $profiles = $Settings.PSObject.Properties['profiles'].Value }
    if ($null -eq $profiles) {
        $profiles = [pscustomobject]@{ defaults = [pscustomobject]@{}; list = @() }
    } elseif ($profiles -is [array]) {
        $profiles = [pscustomobject]@{ defaults = [pscustomobject]@{}; list = $profiles }
    }
    Set-Prop $Settings 'profiles' $profiles

    # Valores por defecto para TODOS los perfiles (PowerShell, CMD, WSL...)
    $defaults = Get-Prop $profiles 'defaults'
    if ($null -eq $defaults) { $defaults = [pscustomobject]@{}; Set-Prop $profiles 'defaults' $defaults }
    $font = Get-Prop $defaults 'font'
    if ($null -eq $font) { $font = [pscustomobject]@{} }
    Set-Prop $font 'face' $FontFace
    if (-not (Get-Prop $font 'size')) { Set-Prop $font 'size' $FontSize }
    Set-Prop $defaults 'font' $font
    Set-Prop $defaults 'bellStyle' @('window', 'taskbar')     # como "Flash visual bell" + rebote del Dock
    Set-Prop $defaults 'autoMarkPrompts' $true                # Shell Integration: marcas de prompt
    Set-Prop $defaults 'showMarksOnScrollbar' $true
    if (-not (Get-Prop $defaults 'padding')) { Set-Prop $defaults 'padding' '8, 6' }
    if ($Background) {
        # Fondo sólido (sin transparencia ni acrílico), igual en todas las pestañas
        Set-Prop $defaults 'background' $Background
        Set-Prop $defaults 'opacity' 100
        Set-Prop $defaults 'useAcrylic' $false
    }

    # Perfil principal: WSL + zsh
    $zshProfile = [pscustomobject][ordered]@{
        guid                 = $ProfileGuid
        name                 = $ProfileName
        commandline          = "wsl.exe -d $Distro"
        startingDirectory    = '~'
        icon                 = [char]::ConvertFromUtf32(0x1F41A)   # 🐚
        colorScheme          = $SchemeName
        font                 = [pscustomobject]@{ face = $FontFace; size = $FontSize }
        cursorShape          = 'bar'
        antialiasingMode     = 'grayscale'
        scrollbarState       = 'visible'
        historySize          = 100000                              # "Unlimited scrollback" (casi)
        hidden               = $false
    }
    $list = @(Get-Prop $profiles 'list' | Where-Object { $_ -and (Get-Prop $_ 'guid') -notin $ProfileGuid, $PwshGuid, $Msys2Guid })
    # Ocultar el perfil automático de esa distro para no ver "Ubuntu" dos veces
    foreach ($p in $list) {
        if ((Get-Prop $p 'source') -eq 'Windows.Terminal.Wsl' -and (Get-Prop $p 'name') -eq $Distro) { Set-Prop $p 'hidden' $true }
    }
    $ours = @($zshProfile)
    if ($PowerShellProfileScript) {
        # PowerShell 7 con el estilo de iTerm-W11, cargado sólo aquí (no se toca tu $PROFILE)
        $ours += [pscustomobject][ordered]@{
            guid        = $PwshGuid
            name        = 'PowerShell (Oh My Posh)'
            commandline = "pwsh.exe -NoLogo -NoExit -Command `". '$PowerShellProfileScript'`""
            startingDirectory = '%USERPROFILE%'
            icon        = [char]::ConvertFromUtf32(0x26A1)   # ⚡
            colorScheme = $SchemeName
            hidden      = $false
        }
    }
    $msys2 = Find-Msys2
    if ($msys2) {
        # MSYS2 UCRT64 (bash con pacman, gcc, make, git...) en una pestaña de la app.
        # -defterm: usa esta pestaña en vez de abrir mintty · -here: arranca en startingDirectory
        $icon = Join-Path $msys2 'ucrt64.ico'
        $ours += [pscustomobject][ordered]@{
            guid              = $Msys2Guid
            name              = 'MSYS2 UCRT64'
            commandline       = "`"$(Join-Path $msys2 'msys2_shell.cmd')`" -defterm -here -no-start -ucrt64 -shell bash"
            startingDirectory = '%USERPROFILE%'
            icon              = $(if (Test-Path $icon) { $icon } else { [char]::ConvertFromUtf32(0x1F6E0) })   # 🛠
            colorScheme       = $SchemeName
            font              = [pscustomobject]@{ face = $FontFace; size = $FontSize }
            hidden            = $false
        }
        Write-Host "    [ok] MSYS2 found: $msys2 -> 'MSYS2 UCRT64' tab" -ForegroundColor Green
    }
    Set-Prop $profiles 'list' ($ours + $list)
    Set-Prop $Settings 'defaultProfile' $ProfileGuid
}

# ---------------------------------------------------------------- opciones globales
function Merge-Globals($Settings) {
    Set-Prop $Settings 'copyOnSelect' $true                       # "Copy to pasteboard on selection"
    Set-Prop $Settings 'focusFollowMouse' $true                   # "Focus follows mouse"
    Set-Prop $Settings 'firstWindowPreference' 'persistedWindowLayout'  # restaurar ventanas/paneles (Window Arrangements)
    Set-Prop $Settings 'tabSwitcherMode' 'mru'                    # Ctrl+Tab en orden de uso, como iTerm2
    # Al abrir la app otra vez (menú Inicio, escritorio, botón derecho): pestaña en la ventana abierta o ventana nueva.
    # Es "Inicio → Comportamiento de nueva instancia" en la configuración de la app.
    if ($WindowMode -eq 'tabs') { Set-Prop $Settings 'windowingBehavior' 'useExisting' }
    elseif ($WindowMode -eq 'new') { Set-Prop $Settings 'windowingBehavior' 'useNew' }
    Set-Prop $Settings 'useAcrylicInTabRow' $false
    if ($Background) {
        # Tema de ventana: barra de pestañas del mismo color que el fondo
        $theme = [pscustomobject][ordered]@{
            name   = 'iTerm-W11'
            window = [pscustomobject]@{ applicationTheme = 'dark'; useMica = $false }
            tabRow = [pscustomobject]@{ background = "$($Background)FF"; unfocusedBackground = "$($Background)FF" }
            tab    = [pscustomobject]@{ background = 'terminalBackground'; unfocusedBackground = '#00000000'; showCloseButton = 'hover' }
        }
        $themes = @(Get-Prop $Settings 'themes' | Where-Object { $_ -and $_.name -ne 'iTerm-W11' })
        Set-Prop $Settings 'themes' (@($themes) + @($theme))
        Set-Prop $Settings 'theme' 'iTerm-W11'
    }
    if ($Standalone) {
        # Sin perfiles generados automáticamente (Ubuntu, PowerShell 7, Azure...): ya tenemos los nuestros
        Set-Prop $Settings 'disabledProfileSources' @('Windows.Terminal.Wsl', 'Windows.Terminal.PowershellCore', 'Windows.Terminal.Azure', 'Windows.Terminal.SSH', 'Windows.Terminal.VisualStudio')
    }
}

# ---------------------------------------------------------------- main
$paths = @(Get-SettingsPaths)
if ($paths.Count -eq 0) {
    Write-Host '    [!] Windows Terminal was not found. Open it once (or install it) and run this script again.' -ForegroundColor Yellow
    exit 1
}

$schemes = Get-Schemes
if (-not ($schemes | Where-Object { $_.name -eq $ColorScheme }) -and
    @('Campbell', 'Campbell Powershell', 'One Half Dark', 'One Half Light', 'Solarized Dark', 'Solarized Light', 'Tango Dark', 'Tango Light', 'Vintage', 'Dark+') -notcontains $ColorScheme) {
    Write-Host "    [!] Unknown color scheme '$ColorScheme'; using 'iTerm2 Default'. (Try -AllSchemes for the ~450 iTerm2 schemes)" -ForegroundColor Yellow
    $ColorScheme = 'iTerm2 Default'
}

foreach ($path in $paths) {
    $raw = if (Test-Path $path) { Get-Content $path -Raw } else { '' }
    if ([string]::IsNullOrWhiteSpace($raw)) {
        $settings = [pscustomobject]@{ '$schema' = 'https://aka.ms/terminal-profiles-schema' }
    } else {
        # Copia original (sólo la primera vez: es la que restaura uninstall.ps1) + copia de cada ejecución
        if (-not (Test-Path "$path.itw-original")) { Copy-Item $path "$path.itw-original" }
        Copy-Item $path "$path.itw-backup-$(Get-Date -Format yyyyMMdd-HHmmss-fff)"
        $settings = $raw | ConvertFrom-Json
    }

    # Esquemas: añadir/reemplazar por nombre
    $names = $schemes | ForEach-Object { $_.name }
    $existing = @(Get-Prop $settings 'schemes' | Where-Object { $_ -and $names -notcontains $_.name })
    Set-Prop $settings 'schemes' (@($existing) + @($schemes))

    Merge-Profiles $settings $ColorScheme
    Merge-Actions  $settings
    Merge-Globals  $settings

    $settings | ConvertTo-Json -Depth 64 | Set-Content -Path $path -Encoding utf8NoBOM
    Write-Host "    [ok] $path" -ForegroundColor Green
}
Write-Host "    [ok] Default profile: '$ProfileName' · color scheme '$ColorScheme' · $($schemes.Count) schemes installed" -ForegroundColor Green
