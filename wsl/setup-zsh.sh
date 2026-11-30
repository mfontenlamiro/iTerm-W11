#!/usr/bin/env bash
# iTerm-W11 — instala zsh + Oh My Zsh + Powerlevel10k + plugins + utilidades estilo iTerm2 en WSL.
# Uso: bash setup-zsh.sh /ruta/al/repo   (install.ps1 lo llama solo)
# Se puede ejecutar varias veces: actualiza lo que ya existe.
set -euo pipefail

REPO="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
ITW="$HOME/.iterm-w11"
OMZ="$HOME/.oh-my-zsh"
CUSTOM="${ZSH_CUSTOM:-$OMZ/custom}"

log()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()   { printf '    \033[32m[ok]\033[0m %s\n' "$*"; }
note() { printf '    \033[33m[!]\033[0m  %s\n' "$*"; }

SUDO=""
USER="${USER:-$(id -un)}"
if [[ $EUID -ne 0 ]]; then SUDO="sudo"; $SUDO -v; fi

# ¿Tenía el usuario su propio .zshrc? (el instalador de Oh My Zsh crea uno si no existe)
HAD_ZSHRC=0; [[ -f "$HOME/.zshrc" ]] && HAD_ZSHRC=1

# ------------------------------------------------------------------ paquetes
log "Instalando paquetes de Linux"
if ! command -v apt-get >/dev/null; then
  note "Esta distro no usa apt. Instala a mano: zsh git curl fzf zoxide bat eza chafa tmux; y vuelve a ejecutar."
  command -v zsh >/dev/null && command -v git >/dev/null && command -v curl >/dev/null || exit 1
else
  apt_install() { $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@"; }
  $SUDO apt-get update -qq || note "apt-get update dio errores; continúo con lo que haya"
  apt_install zsh git curl ca-certificates unzip python3 openssh-client dialog sshpass >/dev/null
  ok "zsh git curl python3 ssh dialog sshpass"
  # Opcionales: si alguno no existe en tu versión de Ubuntu, se salta.
  for p in fzf zoxide bat eza chafa libsixel-bin tmux wslu command-not-found; do
    if apt_install "$p" >/dev/null 2>&1; then ok "$p"; else note "$p no disponible (opcional)"; fi
  done
fi

# ------------------------------------------------------------------ Oh My Zsh
log "Oh My Zsh"
if [[ -d "$OMZ/.git" ]]; then
  git -C "$OMZ" pull --ff-only -q || note "no se pudo actualizar Oh My Zsh"
  ok "actualizado"
else
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
  ok "instalado"
fi

clone_or_update() {
  local url=$1 dest=$2
  if [[ -d "$dest/.git" ]]; then git -C "$dest" pull --ff-only -q || true
  else git clone --depth=1 -q "$url" "$dest"; fi
  ok "$(basename "$dest")"
}

log "Tema y plugins"
clone_or_update https://github.com/romkatv/powerlevel10k.git              "$CUSTOM/themes/powerlevel10k"
clone_or_update https://github.com/zsh-users/zsh-autosuggestions.git      "$CUSTOM/plugins/zsh-autosuggestions"
clone_or_update https://github.com/zsh-users/zsh-syntax-highlighting.git  "$CUSTOM/plugins/zsh-syntax-highlighting"
clone_or_update https://github.com/zsh-users/zsh-completions.git          "$CUSTOM/plugins/zsh-completions"

# fzf: atajos Ctrl+R / Ctrl+T / Alt+C. Las versiones nuevas los traen (`fzf --zsh`); en Ubuntu
# están en /usr/share/doc, que las imágenes "minimizadas" borran. Si faltan, los descargamos.
if command -v fzf >/dev/null && ! fzf --zsh >/dev/null 2>&1 && [[ ! -f /usr/share/doc/fzf/examples/key-bindings.zsh ]]; then
  v=$(fzf --version | awk '{print $1}')
  mkdir -p "$ITW/fzf"
  for f in key-bindings.zsh completion.zsh; do
    curl -fsL "https://raw.githubusercontent.com/junegunn/fzf/$v/shell/$f" -o "$ITW/fzf/$f" \
      || curl -fsL "https://raw.githubusercontent.com/junegunn/fzf/v$v/shell/$f" -o "$ITW/fzf/$f" || true
  done
  ok "atajos de fzf $v"
fi

# ------------------------------------------------------------------ archivos de iTerm-W11
log "Utilidades estilo iTerm2 y configuración"
mkdir -p "$ITW/bin" "$ITW/lib" "$ITW/zsh"
copy_lf() { sed 's/\r$//' "$1" > "$2"; }   # por si el repo llegó con CRLF
for f in "$REPO"/wsl/bin/*;  do [[ -f $f ]] || continue; copy_lf "$f" "$ITW/bin/$(basename "$f")"; chmod +x "$ITW/bin/$(basename "$f")"; done
for f in "$REPO"/wsl/lib/*;  do [[ -f $f ]] || continue; copy_lf "$f" "$ITW/lib/$(basename "$f")"; done
for f in "$REPO"/wsl/zsh/*;  do [[ -f $f ]] || continue; copy_lf "$f" "$ITW/zsh/$(basename "$f")"; done
ok "$(ls "$ITW/bin" | tr '\n' ' ')"

if (( HAD_ZSHRC )) && ! grep -q 'iTerm-W11' "$HOME/.zshrc"; then
  backup="$HOME/.zshrc.pre-iterm-w11-$(date +%Y%m%d-%H%M%S)"
  cp "$HOME/.zshrc" "$backup"
  note "tu .zshrc anterior está en $backup (puedes pasar tus cosas a ~/.zshrc.local)"
fi
copy_lf "$REPO/wsl/zshrc" "$HOME/.zshrc"
# Estilo de prompt por defecto: Rainbow (sólo si todavía no tienes uno; cámbialo con `itw prompt` o `p10k configure`)
if [[ ! -f "$HOME/.p10k.zsh" && -f "$CUSTOM/themes/powerlevel10k/config/p10k-rainbow.zsh" ]]; then
  cp "$CUSTOM/themes/powerlevel10k/config/p10k-rainbow.zsh" "$HOME/.p10k.zsh"
  ok "Powerlevel10k: estilo Rainbow"
fi
ok "~/.zshrc"

# ------------------------------------------------------------------ shell por defecto
ZSH_BIN="$(command -v zsh)"
if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$ZSH_BIN" ]]; then
  $SUDO chsh -s "$ZSH_BIN" "$USER"
  ok "zsh es ahora tu shell por defecto"
fi

log "WSL listo. Abre una pestaña nueva (estilo del prompt: itw prompt rainbow|classic|lean|pure)."
