# iTerm-W11 — shared functions for the it2* utilities
# shellcheck shell=bash

itw_die() { printf '%s: %s\n' "${0##*/}" "$*" >&2; exit 1; }

# Run a Windows PowerShell 5.1 script without quoting problems
# (passed as UTF-16LE/base64 with -EncodedCommand).
itw_ps() {
  command -v powershell.exe >/dev/null || itw_die "powershell.exe not found (is WSL interop disabled?)"
  local enc
  enc=$(printf '%s' "$1" | iconv -f UTF-8 -t UTF-16LE | base64 -w0)
  (cd /mnt/c 2>/dev/null || true; powershell.exe -NoProfile -NonInteractive -Sta -ExecutionPolicy Bypass -EncodedCommand "$enc") | sed 's/\r$//'
}

# Quote a string for PowerShell single quotes
itw_ps_quote() { local s=${1//\'/\'\'}; printf "'%s'" "$s"; }

# A Windows environment folder (%USERPROFILE%, ...) as a Linux path
itw_win_env() {
  local v
  if command -v wslvar >/dev/null; then v=$(wslvar "$1" 2>/dev/null)
  else v=$(cd /mnt/c && cmd.exe /c "echo %$1%" 2>/dev/null | tr -d '\r'); fi
  [[ -n $v ]] && wslpath -u "$v"
}

# Write an escape sequence to the terminal (through tmux if needed)
itw_osc() {
  local seq=$1
  if [[ -n ${TMUX:-} ]]; then seq=$'\ePtmux;'${seq//$'\e'/$'\e\e'}$'\e\\'; fi
  if [[ -w /dev/tty ]]; then printf '%s' "$seq" > /dev/tty; else printf '%s' "$seq"; fi
}
