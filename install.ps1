#Requires -Version 5.1
<#
.SYNOPSIS
    iTerm-W11 — the classic iTerm2 + Oh My Zsh combo, for Windows 11.

.DESCRIPTION
    1. Installs PowerShell 7, Oh My Posh, fzf and zoxide (winget).
    2. Installs the MesloLGS NF font (the one Powerlevel10k recommends).
    3. Installs WSL2 + Ubuntu and, inside it, zsh + Oh My Zsh + Powerlevel10k + plugins
       + the iTerm2-style utilities (imgcat, it2copy, it2dl, it2ul, machines, ...).
    4. Installs the iTerm-W11 APP: a separate, portable copy of Windows Terminal with its own
       icon, shortcuts and iTerm2-like settings (Hotkey Window, panes, broadcast input, marks,
       themes, shortcuts, SSH machines...). Windows' own Terminal and your PowerShell profile
       are NOT touched (like on macOS, where Terminal.app stays and iTerm2 is separate).
       With -UseSystemTerminal, the system Windows Terminal is configured instead.

    Exit codes: 0 = done · 3010 = Windows must restart, then run setup again · 1 = error.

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
    [switch]$UseSystemTerminal,           # configure the system Windows Terminal instead of installing the separate app
    [switch]$NoDesktopShortcut,
    [ValidateSet('', 'tabs', 'new')]
    [string]$WindowMode = '',             # 'tabs' = reopening the app adds a tab to the open window · 'new' = a new window
    [switch]$NoContextMenu,               # do not add "Open in iTerm-W11" to the Explorer right-click menu
    [switch]$PauseAtEnd                   # used by iTerm-W11-Setup.exe: wait for Enter before closing the window
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$env:WSL_UTF8 = '1'   # make wsl.exe print UTF-8 instead of UTF-16
$ItwHome = Join-Path $HOME '.iterm-w11'
New-Item -ItemType Directory -Force -Path $ItwHome | Out-Null
$LogFile = Join-Path $ItwHome 'install.log'
try { Start-Transcript -Path $LogFile -Force | Out-Null } catch { }

function Write-Step([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Write-Ok([string]$m)   { Write-Host "    [ok] $m" -ForegroundColor Green }
function Write-Note([string]$m) { Write-Host "    [!]  $m" -ForegroundColor Yellow }

function Exit-Setup([int]$Code) {
    Write-Host ''
    Write-Host "  (Setup log: $LogFile)" -ForegroundColor DarkGray
    try { Stop-Transcript | Out-Null } catch { }
    if ($PauseAtEnd) {
        Write-Host ''
        if ($Code -eq 0) { Read-Host '  Press Enter to finish' | Out-Null }
        else { Read-Host '  Press Enter to close this window' | Out-Null }
    }
    exit $Code
}

# Windows PowerShell 5.1 turns ANY text an external program writes to stderr into a FATAL error
# when $ErrorActionPreference = 'Stop' (even with 2>$null). So every call to wsl.exe / winget /
# pwsh goes through here.
function Invoke-Native([scriptblock]$Block) {
    $ErrorActionPreference = 'Continue'
    & $Block
}

function Update-SessionPath {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
                [Environment]::GetEnvironmentVariable('Path', 'User')
}

try {

Write-Host ''
Write-Host '   iTerm-W11  ·  iTerm2 + Oh My Zsh  ->  Windows 11' -ForegroundColor Magenta
Write-Host '   ------------------------------------------------' -ForegroundColor Magenta

if ([Environment]::OSVersion.Version.Build -lt 22000) {
    Write-Note 'iTerm-W11 is made for Windows 11 (build 22000+). It may work on Windows 10 21H2+, but it is not tested.'
}

# --------------------------------------------------------------------------------------------
# 1. Windows packages
# --------------------------------------------------------------------------------------------
function Install-WingetPackage([string]$Id, [string]$Label) {
    $null = Invoke-Native { & winget list --id $Id --exact --accept-source-agreements 2>$null }
    if ($LASTEXITCODE -eq 0) { Write-Ok "$Label is already installed"; return }
    Write-Host "    installing $Label..."
    Invoke-Native { & winget install --id $Id --exact --silent --source winget `
        --accept-package-agreements --accept-source-agreements | Out-Host }
    if ($LASTEXITCODE -eq 0) { Write-Ok "$Label installed" }
    else { Write-Note "Could not install $Label (winget code $LASTEXITCODE). Continuing." }
}

if (-not $SkipPackages) {
    Write-Step 'Installing Windows apps (winget)'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget was not found. Install/update "App Installer" from the Microsoft Store and run setup again.'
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
# 2. MesloLGS NF font (Nerd Font patched for Powerlevel10k)
# --------------------------------------------------------------------------------------------
if (-not $SkipFonts) {
    Write-Step 'Installing the MesloLGS NF font'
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
    Write-Step "Setting up WSL2 + $Distro"
    if (-not (Test-WslDistroReady $Distro)) {
        Write-Host ''
        Write-Host "    Installing / opening $Distro for the first time:" -ForegroundColor White
        Write-Host '    1) If a Windows administrator prompt (UAC) appears, accept it.' -ForegroundColor White
        Write-Host '    2) When Ubuntu asks, create your Linux user name and password.' -ForegroundColor White
        Write-Host '       (the password is not shown while you type: that is normal)' -ForegroundColor White
        Write-Host "    3) When you see the Linux prompt, type 'exit' to continue." -ForegroundColor White
        Write-Host '    (If Windows asks to RESTART instead, setup will continue after the restart.)' -ForegroundColor White
        Write-Host ''
        if ((Get-WslDistros) -notcontains $Distro) {
            # Microsoft's standard way: installs the distro and runs its first start right here.
            # (Not --no-launch: some versions leave the distro unregistered -> WSL_E_DISTRO_NOT_FOUND)
            Invoke-Native { & wsl.exe --install -d $Distro }
            if ((Get-WslDistros) -notcontains $Distro -and -not (Test-WslDistroReady $Distro)) {
                # Administrator rights needed and wsl.exe did not elevate by itself: do it in another window
                Write-Host "    Retrying as administrator (another window opens; create your user there and type 'exit')..."
                Start-Process wsl.exe -ArgumentList @('--install', '-d', $Distro) -Verb RunAs -Wait
            }
        } else {
            Invoke-Native { & wsl.exe -d $Distro }
        }
        if (-not (Test-WslDistroReady $Distro)) {
            # Older (appx) distros register through their launcher: ubuntu.exe, ubuntu2404.exe...
            $launcher = ($Distro.ToLower() -replace '[^a-z0-9]', '') + '.exe'
            if (Get-Command $launcher -ErrorAction SilentlyContinue) { Invoke-Native { & $launcher } }
        }
        if (-not (Test-WslDistroReady $Distro)) {
            Write-Note "$Distro cannot start yet. This almost always means Windows must RESTART after installing WSL."
            Write-Note 'Restart the PC: setup continues by itself after you sign in again.'
            Write-Note "If it still fails after restarting, run this by hand:  wsl --install -d $Distro"
            Exit-Setup 3010
        }
    }
    Write-Ok "$Distro is ready"

    if ("$(Invoke-Native { & wsl.exe -d $Distro -e id -u 2>$null })".Trim() -eq '0') {
        Write-Note "The default user of $Distro is root. It works, but a normal user is recommended."
    }

    Write-Step 'Installing zsh + Oh My Zsh + Powerlevel10k inside WSL (it may ask for your Linux password)'
    $repoWsl = "$(Invoke-Native { & wsl.exe -d $Distro -e wslpath -a ($Root -replace '\\', '/') })".Trim()
    # Strip CRLF line endings, in case the repo was cloned with core.autocrlf=true
    Invoke-Native { & wsl.exe -d $Distro -e bash -c "sed 's/\r$//' '$repoWsl/wsl/setup-zsh.sh' > /tmp/itw-setup.sh && bash /tmp/itw-setup.sh '$repoWsl'" }
    if ($LASTEXITCODE -ne 0) { throw "Setup inside WSL failed (code $LASTEXITCODE)." }
    Write-Ok 'zsh is set up'
}

# --------------------------------------------------------------------------------------------
# 4. The iTerm-W11 app (portable, separate Windows Terminal, configured like iTerm2)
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
$AppSettings = Join-Path $AppDir 'settings\settings.json'   # portable mode: settings live next to the .exe
$PsProfileScript = Join-Path $ItwHome 'powershell-profile.ps1'

function Install-ItwApp {
    Write-Step 'Installing the iTerm-W11 app (separate from Windows'' own Terminal)'
    $arch = 'x64'
    if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') { $arch = 'arm64' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # Latest published Windows Terminal (Microsoft's official portable zip)
    $version = $null; $url = $null
    try {
        $rel = Invoke-RestMethod -UseBasicParsing -Uri 'https://api.github.com/repos/microsoft/terminal/releases/latest' -Headers @{ 'User-Agent' = 'iTerm-W11' }
        $asset = $rel.assets | Where-Object { $_.name -match "^Microsoft\.WindowsTerminal_[\d\.]+_$arch\.zip$" } | Select-Object -First 1
        if ($asset) { $url = $asset.browser_download_url; $version = $rel.tag_name }
    } catch {
        Write-Note "Could not check the latest version ($($_.Exception.Message)). Using a known version."
    }
    if (-not $url) {
        $version = 'v1.22.11141.0'
        $url = "https://github.com/microsoft/terminal/releases/download/$version/Microsoft.WindowsTerminal_1.22.11141.0_$arch.zip"
    }

    $verFile = Join-Path $AppHome 'version.txt'
    if ((Test-Path $AppExe) -and (Test-Path $verFile) -and ((Get-Content $verFile -Raw).Trim() -eq $version)) {
        Write-Ok "already installed ($version)"
        return
    }
    $running = @(Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($AppDir, [StringComparison]::OrdinalIgnoreCase) })
    if ($running.Count -gt 0 -and (Test-Path $AppExe)) {
        Write-Note "A new version is available ($version), but the iTerm-W11 app is open. Close it and run setup again to update it."
        return
    }

    Write-Host "    downloading Windows Terminal $version ($arch)..."
    $tmp = Join-Path $env:TEMP ('itw-app-' + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zip = Join-Path $tmp 'wt.zip'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
        Expand-Archive -Path $zip -DestinationPath $tmp
        $exe = Get-ChildItem $tmp -Recurse -Filter 'WindowsTerminal.exe' | Select-Object -First 1
        if (-not $exe) { throw 'The downloaded zip does not contain WindowsTerminal.exe' }

        New-Item -ItemType Directory -Force -Path $AppHome | Out-Null
        # Keep your settings when updating
        $settingsDir = Join-Path $AppDir 'settings'
        $savedSettings = Join-Path $tmp 'settings-saved'
        if (Test-Path $settingsDir) { Move-Item $settingsDir $savedSettings }
        if (Test-Path $AppDir) { Remove-Item $AppDir -Recurse -Force }
        Move-Item $exe.Directory.FullName $AppDir
        if (Test-Path $savedSettings) { Move-Item $savedSettings $settingsDir }
        New-Item -ItemType File -Force -Path (Join-Path $AppDir '.portable') | Out-Null   # portable mode
        Set-Content -Path $verFile -Value $version
    } finally {
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Ok "Windows Terminal $version in $AppDir"
}

# Explorer right-click menu: "Open in iTerm-W11" on a folder, a folder's background and a drive.
# Per user (HKCU\Software\Classes), no admin needed. On Windows 11 it is under "Show more options".
# Two entries: "Open in iTerm-W11" (zsh) and "Open PowerShell here in iTerm-W11". Both always open
# as a NEW TAB of the open window (-w 0 new-tab), or open the app if it is closed.
$ContextMenuPlaces = @('Directory', 'Directory\Background', 'Drive')
$ContextMenuKeys = foreach ($p in $ContextMenuPlaces) { "$p\shell\iTerm-W11"; "$p\shell\iTerm-W11-PowerShell" }
$WinPowerShellGuid = '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}'   # Windows Terminal's built-in "Windows PowerShell"
$ItwZshGuid        = '{6f3c2b1e-8d4a-4f0e-9c7b-2a1d5e9f0c11}'   # "zsh (Oh My Zsh)" (windows\configure-terminal.ps1)
$ItwPwshGuid       = '{6f3c2b1e-8d4a-4f0e-9c7b-2a1d5e9f0c12}'   # "PowerShell (Oh My Posh)" (windows\configure-terminal.ps1)
function Set-ItwContextMenu {
    $icon = Join-Path $AppHome 'iterm-w11.ico'
    # The PowerShell tab of the app if it was installed; otherwise Windows PowerShell
    $psProfile = if ($SkipPowerShellProfile) { $WinPowerShellGuid } else { $ItwPwshGuid }
    $psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    foreach ($p in $ContextMenuPlaces) {
        # %V = the folder. A drive is "C:\": a backslash before the closing quote would escape it,
        # so drives get "%V." ("C:\." = the same folder)
        $dir = if ($p -eq 'Drive') { '"%V."' } else { '"%V"' }
        $entries = @(
            @{ Key = "$p\shell\iTerm-W11";            Text = 'Open in iTerm-W11';                 Icon = $icon
               Cmd = "`"$AppExe`" -w 0 new-tab -p `"$ItwZshGuid`" -d $dir" },
            @{ Key = "$p\shell\iTerm-W11-PowerShell"; Text = 'Open PowerShell here in iTerm-W11'; Icon = "$psExe,0"
               Cmd = "`"$AppExe`" -w 0 new-tab -p `"$psProfile`" -d $dir" }
        )
        foreach ($e in $entries) {
            $key = "HKCU:\Software\Classes\$($e.Key)"
            New-Item -Path "$key\command" -Force | Out-Null
            Set-ItemProperty -Path $key -Name '(default)' -Value $e.Text
            Set-ItemProperty -Path $key -Name 'Icon' -Value $e.Icon
            Set-ItemProperty -Path "$key\command" -Name '(default)' -Value $e.Cmd
        }
    }
}
function Remove-ItwContextMenu {
    foreach ($k in $ContextMenuKeys) { Remove-Item "HKCU:\Software\Classes\$k" -Recurse -Force -ErrorAction SilentlyContinue }
}

function New-ItwShortcut([string]$Path) {
    $ws = New-Object -ComObject WScript.Shell
    $lnk = $ws.CreateShortcut($Path)
    $lnk.TargetPath = $AppExe
    $lnk.WorkingDirectory = $HOME
    $lnk.IconLocation = (Join-Path $AppHome 'iterm-w11.ico') + ',0'
    $lnk.Description = 'iTerm-W11 - iTerm2 + Oh My Zsh for Windows 11'
    $lnk.Save()
}

if (-not $SkipTerminal) {
    if (-not $pwshPath) {
        Write-Note 'PowerShell 7 (pwsh) is needed to write the settings. Install it and run setup again.'
    } else {
        if (-not $SkipPowerShellProfile) {
            Copy-Item (Join-Path $Root 'windows\powershell-profile.ps1') $PsProfileScript -Force
        }
        $cfgArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Root 'windows\configure-terminal.ps1'),
                     '-Distro', $Distro, '-ColorScheme', $ColorScheme)
        if ($AllSchemes) { $cfgArgs += '-AllSchemes' }

        if ($UseSystemTerminal) {
            Write-Step 'Configuring the system Windows Terminal like iTerm2'
            Invoke-Native { & $pwshPath @cfgArgs }
        } else {
            Install-ItwApp
            Copy-Item (Join-Path $Root 'assets\iterm-w11.ico') (Join-Path $AppHome 'iterm-w11.ico') -Force
            Write-Step 'Configuring the iTerm-W11 app'
            # Hotkey: Alt+` (the key left of 1), so it does not clash with Win+` of Windows' Terminal
            $cfgArgs += @('-SettingsPath', $AppSettings, '-Standalone', '-HotkeyKeys', 'alt+sc(41)')
            if ($WindowMode) { $cfgArgs += @('-WindowMode', $WindowMode) }
            if (-not $SkipPowerShellProfile) { $cfgArgs += @('-PowerShellProfileScript', $PsProfileScript) }
            Invoke-Native { & $pwshPath @cfgArgs }

            $startMenu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\iTerm-W11.lnk'
            New-ItwShortcut $startMenu
            Write-Ok 'Start menu shortcut: iTerm-W11'
            $desktop = [Environment]::GetFolderPath('Desktop')
            if (-not $NoDesktopShortcut -and $desktop) {
                New-ItwShortcut (Join-Path $desktop 'iTerm-W11.lnk')
                Write-Ok 'Desktop shortcut: iTerm-W11'
            }
            if ($NoContextMenu) {
                Remove-ItwContextMenu
            } else {
                Set-ItwContextMenu
                Write-Ok 'Right-click menu: "Open in iTerm-W11" + "Open PowerShell here in iTerm-W11" (Windows 11: Show more options)'
            }
        }
        if ($LASTEXITCODE -ne 0) { Write-Note 'The terminal settings did not finish correctly (see the message above).' }
    }
}

# "SSH Machines" menu of the app (generated by the `machines` command inside WSL)
if (-not $SkipWSL -and -not $SkipTerminal) {
    Invoke-Native { & wsl.exe -d $Distro -e bash -lc '~/.iterm-w11/bin/machines sync' 2>$null | Out-Null }
    if ($LASTEXITCODE -eq 0) { Write-Ok '"SSH Machines" menu ready (Ctrl+Shift+O = Quick connect)' }
}

# Only with -UseSystemTerminal: add the style to the user's PowerShell 7 profile.
# (In the separate app, the "PowerShell (Oh My Posh)" profile loads it by itself.)
if ($UseSystemTerminal -and -not $SkipPowerShellProfile -and $pwshPath) {
    Write-Step 'Configuring your PowerShell 7 profile (Oh My Posh + PSReadLine)'
    $profilePath = "$(Invoke-Native { & $pwshPath -NoProfile -Command '$PROFILE.CurrentUserCurrentHost' })".Trim()
    New-Item -ItemType Directory -Force -Path (Split-Path $profilePath) | Out-Null
    $line = '. "$HOME\.iterm-w11\powershell-profile.ps1"  # iTerm-W11'
    if (-not (Test-Path $profilePath) -or -not (Select-String -Path $profilePath -SimpleMatch 'iTerm-W11' -Quiet)) {
        Add-Content -Path $profilePath -Value "`n$line" -Encoding UTF8
    }
    Write-Ok "Profile: $profilePath"
}

Write-Host ''
if ($UseSystemTerminal) {
    Write-Host '  Done! Open Windows Terminal (or press Win+` for the Hotkey Window).' -ForegroundColor Green
} else {
    Write-Host '  Done! Open "iTerm-W11" from the Start menu or the desktop.' -ForegroundColor Green
    Write-Host '  While the app is open, Alt+` (the key left of 1) drops down the Hotkey Window.' -ForegroundColor Green
}
Write-Host '  Inside zsh, type "itw help" to see the iTerm2-style utilities.' -ForegroundColor Green
Exit-Setup 0

} catch {
    Write-Host ''
    Write-Host "  [x] Setup stopped: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host '      Fix the problem above and run setup again (what is already done is skipped).' -ForegroundColor Red
    Exit-Setup 1
}
