# iTerm-W11 — perfil de PowerShell 7 para las pestañas nativas de Windows.
# Prompt tipo Powerlevel10k (Oh My Posh), sugerencias tipo zsh-autosuggestions (PSReadLine),
# z (zoxide), Ctrl+R/Ctrl+T (fzf) y alias de macOS (open, pbcopy, pbpaste).

# ---- Prompt
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    $theme = if ($env:POSH_THEMES_PATH -and (Test-Path "$env:POSH_THEMES_PATH\powerlevel10k_rainbow.omp.json")) {
        "$env:POSH_THEMES_PATH\powerlevel10k_rainbow.omp.json"
    } else {
        'https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/powerlevel10k_rainbow.omp.json'
    }
    if ($env:ITW_POSH_THEME) { $theme = $env:ITW_POSH_THEME }
    oh-my-posh init pwsh --config $theme | Invoke-Expression
}

# ---- Shell Integration con Windows Terminal: directorio actual (OSC 9;9) para duplicar paneles
$Global:__itwPrompt = $function:prompt
function Global:prompt {
    $out = & $Global:__itwPrompt
    $loc = $executionContext.SessionState.Path.CurrentLocation
    if ($loc.Provider.Name -eq 'FileSystem') { $out = "$([char]27)]9;9;`"$($loc.ProviderPath)`"$([char]27)\" + $out }
    $out
}

# ---- Autosugerencias + historial (como zsh-autosuggestions + history-substring-search)
if (Get-Module -ListAvailable PSReadLine) {
    Import-Module PSReadLine
    try {
        Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd -MaximumHistoryCount 100000 -BellStyle None
        Set-PSReadLineOption -Colors @{ InlinePrediction = "`e[38;5;244m" }
    } catch { }
    Set-PSReadLineKeyHandler -Key UpArrow   -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
    Set-PSReadLineKeyHandler -Key Tab       -Function MenuComplete
    Set-PSReadLineKeyHandler -Key 'Ctrl+Spacebar' -Function AcceptSuggestion
    Set-PSReadLineKeyHandler -Key F2        -Function SwitchPredictionView   # vista en lista
}

# ---- z (zoxide)
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# ---- fzf: Ctrl+R historial
if (Get-Command fzf -ErrorAction SilentlyContinue) {
    Set-PSReadLineKeyHandler -Key 'Ctrl+r' -ScriptBlock {
        $hist = Get-Content (Get-PSReadLineOption).HistorySavePath -ErrorAction SilentlyContinue
        [array]::Reverse($hist)
        $sel = $hist | Select-Object -Unique | fzf --height 40% --reverse --no-sort
        if ($sel) {
            [Microsoft.PowerShell.PSConsoleReadLine]::RevertLine()
            [Microsoft.PowerShell.PSConsoleReadLine]::Insert($sel)
        }
    }
}

# ---- Hábitos de macOS
function open   { param([string]$Path = '.') Invoke-Item $Path }
function pbcopy { $input | Set-Clipboard }
function pbpaste { Get-Clipboard }
function which  { param($Name) (Get-Command $Name -ErrorAction SilentlyContinue).Source }
function zsh    { wsl.exe ~ }   # salta a zsh en WSL
