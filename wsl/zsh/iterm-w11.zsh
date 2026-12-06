# iTerm-W11 — integración de zsh con Windows Terminal (el equivalente a la
# "Shell Integration" de iTerm2) + comodidades de macOS.
# No imprimir nada aquí durante la carga: rompería el instant prompt de Powerlevel10k.

export ITW_HOME="${ITW_HOME:-$HOME/.iterm-w11}"
typeset -U path
path=("$ITW_HOME/bin" "$HOME/.local/bin" $path)

zmodload zsh/datetime

# Usuario / contraseña de git (https): muestra un * por cada carácter (el de git no muestra nada).
# Para no tener que escribirlos nunca: `itw github` (inicia sesión una vez con el navegador).
[[ -z ${GIT_ASKPASS:-} && -x $ITW_HOME/bin/itw-askpass ]] && export GIT_ASKPASS=$ITW_HOME/bin/itw-askpass
autoload -Uz add-zsh-hook

# ------------------------------------------------------------------ historial
HISTSIZE=100000
SAVEHIST=100000
setopt HIST_IGNORE_ALL_DUPS HIST_REDUCE_BLANKS SHARE_HISTORY

# ------------------------------------------------------------------ Shell Integration
# 1) Marcas de prompt (OSC 133): permiten saltar entre comandos (Ctrl+Shift+↑/↓),
#    ver marcas en la barra de scroll y el historial de comandos (Ctrl+Shift+H).
if [[ $ZSH_THEME == powerlevel10k/* ]]; then
  typeset -g POWERLEVEL9K_TERM_SHELL_INTEGRATION=true
  # Transient prompt: al ejecutar un comando, su prompt se reduce a "❯ comando".
  # Windows Terminal reajusta el texto antiguo al cambiar el tamaño de la ventana y
  # los prompts completos (con la parte derecha: ✔, hora...) se descolocan; así no.
  # Para desactivarlo: `typeset -g POWERLEVEL9K_TRANSIENT_PROMPT=off` en ~/.zshrc.local
  typeset -g POWERLEVEL9K_TRANSIENT_PROMPT=always
  # Your prompt colors (`itw prompt color ...`), on top of the style in ~/.p10k.zsh
  [[ -f $ITW_HOME/prompt-colors.zsh ]] && source $ITW_HOME/prompt-colors.zsh
  (( $+functions[p10k] )) && p10k reload 2>/dev/null
else
  _itw_mark_precmd()  { local ret=$?; [[ -n $_itw_in_cmd ]] && printf '\e]133;D;%s\a' "$ret"; unset _itw_in_cmd; printf '\e]133;A\a'; }
  _itw_mark_preexec() { printf '\e]133;C\a'; _itw_in_cmd=1; }
  add-zsh-hook precmd  _itw_mark_precmd
  add-zsh-hook preexec _itw_mark_preexec
  [[ $PROMPT != *$'\e]133;B'* ]] && PROMPT+=$'%{\e]133;B\a%}'
fi

# 2) Directorio actual (OSC 9;9): los paneles/pestañas duplicados (Ctrl+Alt+D)
#    se abren en la misma carpeta, como "Reuse previous session's directory".
if [[ -n ${WT_SESSION:-} ]] && (( $+commands[wslpath] )); then
  _itw_last_pwd=""
  _itw_cwd_precmd() {
    [[ $PWD == "$_itw_last_pwd" ]] && return
    _itw_last_pwd=$PWD
    _itw_win_pwd=$(wslpath -w "$PWD" 2>/dev/null) || return
  }
  _itw_cwd_emit() { [[ -n $_itw_win_pwd ]] && printf '\e]9;9;%s\e\\' "$_itw_win_pwd"; }
  add-zsh-hook precmd _itw_cwd_precmd
  add-zsh-hook precmd _itw_cwd_emit
fi

# 3) Título de la pestaña = directorio (OMZ ya lo hace; Badges -> usa `it2title`).

# ------------------------------------------------------------------ alertas (como "Alert when idle / on next mark")
# Si un comando tarda más de ITW_NOTIFY_AFTER segundos: campana (parpadeo de la barra
# de tareas) + notificación de Windows. Pon ITW_NOTIFY_AFTER=0 para desactivarlo.
: ${ITW_NOTIFY_AFTER:=30}
typeset -ga ITW_NOTIFY_IGNORE
(( ${#ITW_NOTIFY_IGNORE} )) || ITW_NOTIFY_IGNORE=(vim nvim vi nano micro less more man ssh mosh tmux top htop btop watch tail fzf zsh bash python python3 node ipython)
_itw_timer_preexec() { _itw_cmd_start=$EPOCHSECONDS; _itw_cmd_line=$1; }
_itw_timer_precmd() {
  local st=$?
  [[ -z ${_itw_cmd_start:-} ]] && return
  local elapsed=$(( EPOCHSECONDS - _itw_cmd_start ))
  unset _itw_cmd_start
  (( ITW_NOTIFY_AFTER > 0 && elapsed >= ITW_NOTIFY_AFTER )) || return
  local first=${${(z)_itw_cmd_line}[1]}
  (( ${ITW_NOTIFY_IGNORE[(Ie)$first]} )) && return
  printf '\a'
  local title="✔ Done"
  (( st != 0 )) && title="✘ Failed (exit code $st)"
  (( $+commands[it2notify] )) && it2notify "$title" "$_itw_cmd_line  (${elapsed}s)" >/dev/null 2>&1 &!
}
add-zsh-hook preexec _itw_timer_preexec
add-zsh-hook precmd  _itw_timer_precmd

# ------------------------------------------------------------------ machines (SSH bookmarks): completion
_itw_machines() {
  local -a cmds names
  cmds=('quick:IP / user / password form' 'manage:add, edit, delete, connect' 'add:save a machine'
        'list:show all' 'edit:change its details' 'rm:delete it' 'key:log in without a password'
        'connect:connect' 'sync:rebuild the app menu' 'help:help')
  names=(${(f)"$(machines _names 2>/dev/null)"})
  if (( CURRENT == 2 )); then _describe 'command' cmds; _describe 'machine' names
  else _describe 'machine' names; fi
}
(( $+functions[compdef] )) && compdef _itw_machines machines maquinas

# ------------------------------------------------------------------ hábitos de macOS
alias pbcopy='it2copy'
alias pbpaste='it2paste'
if (( $+commands[wslview] )); then
  alias open='wslview'
  export BROWSER=wslview
else
  # Sin wslu: itw-browser abre las URL con el navegador de Windows (gh auth login, etc.)
  export BROWSER=itw-browser
  open() {
    local t=${1:-.}
    if [[ $t == *://* ]]; then itw-browser "$t"
    else explorer.exe "$(wslpath -w "$t")"; true; fi
  }
fi
(( $+commands[batcat] )) && ! (( $+commands[bat] )) && alias bat='batcat'
if (( $+commands[eza] )); then
  alias ls='eza --icons --group-directories-first'
  alias ll='eza -l --icons --git --group-directories-first'
  alias la='eza -la --icons --git --group-directories-first'
  alias tree='eza --tree --icons'
fi

# ------------------------------------------------------------------ teclado (como Natural Text Editing de iTerm2)
bindkey '^[[1;3D' backward-word        # Alt+←
bindkey '^[[1;3C' forward-word         # Alt+→
bindkey '^[[1;5D' backward-word        # Ctrl+←
bindkey '^[[1;5C' forward-word         # Ctrl+→
bindkey '^H'      backward-kill-word   # Ctrl+Backspace
bindkey '^[[3;5~' kill-word            # Ctrl+Supr
bindkey '^[[H'    beginning-of-line    # Inicio
bindkey '^[[F'    end-of-line          # Fin
bindkey '^ '      autosuggest-accept   # Ctrl+Espacio acepta la sugerencia
