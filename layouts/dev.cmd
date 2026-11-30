@echo off
rem iTerm-W11 — "Window Arrangement" de ejemplo: zsh grande a la izquierda,
rem dos paneles a la derecha (zsh + PowerShell). Haz doble clic o ejecútalo desde Win+R.
wt -w new -p "zsh (Oh My Zsh)" ; split-pane -V -s 0.4 -p "zsh (Oh My Zsh)" ; split-pane -H -p "PowerShell" ; move-focus left
