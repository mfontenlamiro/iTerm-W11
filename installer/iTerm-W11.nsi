; iTerm-W11 — Windows installer (NSIS)
;
; Build (Linux or Windows, NSIS 3):   makensis installer/iTerm-W11.nsi
; Output:                             dist/iTerm-W11-Setup-<version>.exe
;
; The installer copies the iTerm-W11 files and runs install.ps1 in a console window
; (WSL/Ubuntu first start, Linux password for sudo...). If Windows must restart after
; installing WSL, setup resumes automatically after the next sign-in.

Unicode true
SetCompressor /SOLID lzma
ManifestDPIAware true

!define APPNAME   "iTerm-W11"
!define SRC       ".."
!define /file VERSION "${SRC}\VERSION"
!define UNINSTKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPNAME}"
!define RUNONCE   "Software\Microsoft\Windows\CurrentVersion\RunOnce"
!define PS        "$WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"

Name "${APPNAME}"
Caption "${APPNAME} ${VERSION} Setup"
OutFile "${SRC}\dist\iTerm-W11-Setup-${VERSION}.exe"
InstallDir "$LOCALAPPDATA\Programs\iTerm-W11"
RequestExecutionLevel user          ; per-user install (install.ps1 asks for admin only for WSL)
BrandingText "iTerm-W11 ${VERSION}"

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName"     "${APPNAME}"
VIAddVersionKey "ProductVersion"  "${VERSION}"
VIAddVersionKey "FileVersion"     "${VERSION}"
VIAddVersionKey "FileDescription" "iTerm-W11 Setup - iTerm2 + Oh My Zsh for Windows 11"
VIAddVersionKey "LegalCopyright"  "iTerm-W11"

!include MUI2.nsh
!include LogicLib.nsh
!include x64.nsh

!define MUI_ICON   "${SRC}\assets\iterm-w11.ico"
!define MUI_UNICON "${SRC}\assets\iterm-w11.ico"
!define MUI_ABORTWARNING
!define MUI_COMPONENTSPAGE_SMALLDESC

!define MUI_WELCOMEPAGE_TITLE "Welcome to iTerm-W11"
!define MUI_WELCOMEPAGE_TEXT "The classic iTerm2 + Oh My Zsh combo, for Windows 11.$\r$\n$\r$\n\
This will install:$\r$\n\
  - the iTerm-W11 app (separate from Windows' own Terminal)$\r$\n\
  - WSL2 + Ubuntu with zsh, Oh My Zsh and Powerlevel10k$\r$\n\
  - iTerm2-style tools and SSH Machines (quick connect)$\r$\n$\r$\n\
An internet connection is needed. The work is done in a console window: \
you will create a Linux user the first time, and Windows may need one restart \
(setup then continues by itself).$\r$\n$\r$\n\
Click Next to continue."
!insertmacro MUI_PAGE_WELCOME

!insertmacro MUI_PAGE_COMPONENTS

!define MUI_INSTFILESPAGE_FINISHHEADER_TEXT "Setup finished"
!insertmacro MUI_PAGE_INSTFILES

!define MUI_FINISHPAGE_TITLE "iTerm-W11 is ready"
!define MUI_FINISHPAGE_TEXT "Open iTerm-W11 from the Start menu or the desktop.$\r$\n$\r$\n\
  - Ctrl+Shift+O: Quick SSH connect$\r$\n\
  - Alt+` (key left of 1): Hotkey Window$\r$\n\
  - itw help (inside zsh): all the tools"
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Open iTerm-W11 now"
!define MUI_FINISHPAGE_RUN_FUNCTION LaunchApp
!define MUI_PAGE_CUSTOMFUNCTION_SHOW FinishShow
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

Var SetupArgs
Var SetupResult

; ------------------------------------------------------------------------------ components
Section "iTerm-W11 (required)" SecCore
  SectionIn RO
  SetOutPath "$INSTDIR\setup"
  File "${SRC}\install.ps1"
  File "${SRC}\README.md"
  File "${SRC}\VERSION"
  File /r "${SRC}\assets"
  File /r "${SRC}\schemes"
  File /r /x "__pycache__" "${SRC}\wsl"
  File /r "${SRC}\windows"
  File /r "${SRC}\fragments"
  File /r "${SRC}\layouts"

  WriteUninstaller "$INSTDIR\Uninstall iTerm-W11.exe"
  WriteRegStr   HKCU "${UNINSTKEY}" "DisplayName"     "${APPNAME}"
  WriteRegStr   HKCU "${UNINSTKEY}" "DisplayVersion"  "${VERSION}"
  WriteRegStr   HKCU "${UNINSTKEY}" "Publisher"       "iTerm-W11"
  WriteRegStr   HKCU "${UNINSTKEY}" "DisplayIcon"     "$INSTDIR\setup\assets\iterm-w11.ico"
  WriteRegStr   HKCU "${UNINSTKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr   HKCU "${UNINSTKEY}" "UninstallString" '"$INSTDIR\Uninstall iTerm-W11.exe"'
  WriteRegStr   HKCU "${UNINSTKEY}" "URLInfoAbout"    "https://github.com/mfontenlamiro/iTerm-W11"
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoModify"        1
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoRepair"        1
  WriteRegDWORD HKCU "${UNINSTKEY}" "EstimatedSize"   60000
SectionEnd

Section "Desktop shortcut" SecDesktop
SectionEnd

Section "Right-click menu (Open in iTerm-W11 / PowerShell)" SecContext
SectionEnd

Section "Open as tabs in one window" SecTabs
SectionEnd

Section "PowerShell tab with Oh My Posh" SecPwsh
SectionEnd

Section /o "All ~450 iTerm2 color schemes" SecSchemes
SectionEnd

; Runs install.ps1 (hidden section, always last)
Section "-Run setup" SecRun
  StrCpy $SetupArgs "-PauseAtEnd"
  ${IfNot} ${SectionIsSelected} ${SecDesktop}
    StrCpy $SetupArgs "$SetupArgs -NoDesktopShortcut"
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecContext}
    StrCpy $SetupArgs "$SetupArgs -NoContextMenu"
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecTabs}
    StrCpy $SetupArgs "$SetupArgs -WindowMode tabs"
  ${Else}
    StrCpy $SetupArgs "$SetupArgs -WindowMode new"
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecPwsh}
    StrCpy $SetupArgs "$SetupArgs -SkipPowerShellProfile"
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecSchemes}
    StrCpy $SetupArgs "$SetupArgs -AllSchemes"
  ${EndIf}

  DetailPrint "Setup is running in a console window. Follow the instructions there..."
  ; 64-bit PowerShell: a 32-bit one would not find wsl.exe (System32 redirection)
  ${If} ${RunningX64}
    ${DisableX64FSRedirection}
  ${EndIf}
  ExecWait '"${PS}" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\setup\install.ps1" $SetupArgs' $SetupResult
  ${If} ${RunningX64}
    ${EnableX64FSRedirection}
  ${EndIf}
  DetailPrint "Setup exit code: $SetupResult"

  ${If} $SetupResult == 3010
    ; WSL needs a restart: continue automatically after the next sign-in
    WriteRegStr HKCU "${RUNONCE}" "iTerm-W11 Setup" '"${PS}" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\setup\install.ps1" $SetupArgs'
    MessageBox MB_YESNO|MB_ICONINFORMATION "Windows needs to restart to finish installing WSL.$\r$\n$\r$\nSetup will continue automatically after you sign in again.$\r$\n$\r$\nRestart now?" IDNO +2
      Reboot
  ${ElseIf} $SetupResult != 0
    MessageBox MB_OK|MB_ICONEXCLAMATION "Setup did not finish (code $SetupResult).$\r$\n$\r$\nSee the console window or the log at$\r$\n$PROFILE\.iterm-w11\install.log$\r$\n$\r$\nThen run iTerm-W11 Setup again: what is already done is skipped."
  ${EndIf}
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecCore}    "The iTerm-W11 app, WSL2 + Ubuntu, zsh + Oh My Zsh + Powerlevel10k, iTerm2-style tools and SSH Machines."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "An iTerm-W11 shortcut on the desktop (there is always one in the Start menu)."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecContext} "'Open in iTerm-W11' (zsh) and 'Open PowerShell here in iTerm-W11', as a new tab, when you right-click a folder, the inside of a folder or a drive in Explorer (Windows 11: under Show more options)."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecTabs}    "Opening iTerm-W11 again (Start menu, desktop, right-click menu) adds a tab to the open window. Unchecked: a new window every time. Change it later with 'itw window tabs|new'."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecPwsh}    "A 'PowerShell (Oh My Posh)' tab with a Powerlevel10k-like prompt (installs PowerShell 7, Oh My Posh, fzf, zoxide)."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecSchemes} "Download the ~450 color schemes of the iTerm2-Color-Schemes project (4 are always included)."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; ------------------------------------------------------------------------------ finish page
Function FinishShow
  ; Only offer "Open iTerm-W11 now" when setup finished and the app exists
  ${If} $SetupResult != 0
  ${OrIfNot} ${FileExists} "$INSTDIR\app\WindowsTerminal.exe"
    ${NSD_Uncheck} $mui.FinishPage.Run
    EnableWindow $mui.FinishPage.Run 0
  ${EndIf}
FunctionEnd

Function LaunchApp
  ${If} ${FileExists} "$INSTDIR\app\WindowsTerminal.exe"
    Exec '"$INSTDIR\app\WindowsTerminal.exe"'
  ${EndIf}
FunctionEnd

; ------------------------------------------------------------------------------ uninstaller
Section "Uninstall"
  StrCpy $0 ""
  MessageBox MB_YESNO|MB_ICONQUESTION "Also remove iTerm-W11's files inside Ubuntu?$\r$\n$\r$\n\
(zsh integration, utilities and your saved SSH machines; your previous .zshrc is restored)$\r$\n$\r$\n\
Ubuntu, Oh My Zsh and PowerShell 7 are not uninstalled in any case." IDYES +2
    StrCpy $0 "-KeepWSL"

  ${If} ${RunningX64}
    ${DisableX64FSRedirection}
  ${EndIf}
  ExecWait '"${PS}" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\setup\windows\uninstall.ps1" $0' $1
  ${If} ${RunningX64}
    ${EnableX64FSRedirection}
  ${EndIf}
  ${If} $1 == 2
    MessageBox MB_OK|MB_ICONEXCLAMATION "Close the iTerm-W11 app and run the uninstaller again."
    Abort
  ${EndIf}

  DeleteRegValue HKCU "${RUNONCE}" "iTerm-W11 Setup"
  DeleteRegKey HKCU "${UNINSTKEY}"
  DeleteRegKey HKCU "Software\Classes\Directory\shell\iTerm-W11"
  DeleteRegKey HKCU "Software\Classes\Directory\Background\shell\iTerm-W11"
  DeleteRegKey HKCU "Software\Classes\Drive\shell\iTerm-W11"
  DeleteRegKey HKCU "Software\Classes\Directory\shell\iTerm-W11-PowerShell"
  DeleteRegKey HKCU "Software\Classes\Directory\Background\shell\iTerm-W11-PowerShell"
  DeleteRegKey HKCU "Software\Classes\Drive\shell\iTerm-W11-PowerShell"
  RMDir /r "$INSTDIR\setup"
  RMDir /r "$INSTDIR\app"
  Delete "$INSTDIR\Uninstall iTerm-W11.exe"
  Delete "$INSTDIR\version.txt"
  Delete "$INSTDIR\iterm-w11.ico"
  RMDir "$INSTDIR"
SectionEnd
