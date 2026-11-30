# iTerm-W11 — funciones compartidas por las utilidades it2*
# shellcheck shell=bash

itw_die() { printf '%s: %s\n' "${0##*/}" "$*" >&2; exit 1; }

# Ejecuta un script de Windows PowerShell 5.1 sin problemas de comillas
# (se pasa codificado en UTF-16LE/base64 con -EncodedCommand).
itw_ps() {
  command -v powershell.exe >/dev/null || itw_die "no encuentro powershell.exe (¿interop de WSL desactivado?)"
  local enc
  enc=$(printf '%s' "$1" | iconv -f UTF-8 -t UTF-16LE | base64 -w0)
  (cd /mnt/c 2>/dev/null || true; powershell.exe -NoProfile -NonInteractive -Sta -ExecutionPolicy Bypass -EncodedCommand "$enc") | sed 's/\r$//'
}

# Escapa una cadena para meterla entre comillas simples de PowerShell
itw_ps_quote() { local s=${1//\'/\'\'}; printf "'%s'" "$s"; }

# Ruta de una carpeta de Windows (%USERPROFILE%, etc.) como ruta de Linux
itw_win_env() {
  local v
  if command -v wslvar >/dev/null; then v=$(wslvar "$1" 2>/dev/null)
  else v=$(cd /mnt/c && cmd.exe /c "echo %$1%" 2>/dev/null | tr -d '\r'); fi
  [[ -n $v ]] && wslpath -u "$v"
}

# Escribe una secuencia de escape al terminal (atravesando tmux si hace falta)
itw_osc() {
  local seq=$1
  if [[ -n ${TMUX:-} ]]; then seq=$'\ePtmux;'${seq//$'\e'/$'\e\e'}$'\e\\'; fi
  if [[ -w /dev/tty ]]; then printf '%s' "$seq" > /dev/tty; else printf '%s' "$seq"; fi
}
