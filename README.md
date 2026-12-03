# iTerm-W11 · iTerm2 + Oh My Zsh para Windows 11

El combo clásico de macOS (**iTerm2 + Oh My Zsh + Powerlevel10k**) recreado en Windows 11 con
**Windows Terminal + WSL2 + zsh**, configurado para que se sienta como iTerm2 y con las
**utilidades de iTerm2** (`imgcat`, `it2copy`, `it2dl`, `it2ul`, …) reescritas para Windows.

**Es una app aparte**, como iTerm2 en el Mac: el Terminal de Windows sigue ahí, intacto, y
**iTerm-W11** aparece en el menú Inicio con su propio icono y su propia configuración
(por dentro es una copia portable del Windows Terminal oficial de Microsoft).

```
App iTerm-W11     ──►  WSL2 (Ubuntu)  ──►  zsh + Oh My Zsh + Powerlevel10k + plugins
   ▲ Hotkey Window, paneles, broadcast,        ▲ autosuggestions, syntax-highlighting,
     marcas, temas de iTerm2, Sixel              fzf, zoxide, imgcat, it2copy, it2dl...
```


📘 **Documentación completa del proyecto** (arquitectura, comandos, archivos, decisiones técnicas, desarrollo): [`docs/PROYECTO.md`](docs/PROYECTO.md)

## Instalación

En **PowerShell** (no hace falta abrirlo como administrador; pedirá permiso sólo para instalar WSL):

```powershell
irm https://raw.githubusercontent.com/mfontenlamiro/iTerm-W11/HEAD/bootstrap.ps1 | iex
```

No necesitas tener Git instalado. Si ya lo tienes, también puedes clonar el repositorio:

```powershell
git clone https://github.com/mfontenlamiro/iTerm-W11.git
cd iTerm-W11
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Qué pasará:

1. Instala con `winget`: PowerShell 7, Oh My Posh, fzf, zoxide.
2. Instala la fuente **MesloLGS NF** (la de Powerlevel10k).
3. Instala **WSL2 + Ubuntu**. La primera vez te pide crear usuario/contraseña de Linux → luego escribe `exit`.
   *Si Windows pide reiniciar, reinicia y vuelve a ejecutar `install.ps1`; se salta lo que ya está hecho.*
4. Dentro de Ubuntu: zsh, Oh My Zsh, Powerlevel10k, plugins y utilidades (te pedirá tu contraseña de Linux para `sudo`).
5. Instala la **app iTerm-W11** en `%LOCALAPPDATA%\Programs\iTerm-W11` con accesos directos en el menú Inicio y el escritorio.
   **No toca** el Terminal de Windows ni tu perfil de PowerShell.
6. Abre **iTerm-W11**: el prompt es **Powerlevel10k** con el estilo **Rainbow** (cámbialo con `itw prompt`).

### Opciones

| Opción | Qué hace |
|---|---|
| `-ColorScheme 'Dracula'` | Esquema por defecto. Incluidos: `iTerm2 Default`, `Dracula`, `Tokyo Night`, `Catppuccin Mocha` (+ los de Windows Terminal) |
| `-AllSchemes` | Descarga e instala los **~450 esquemas** de [iTerm2-Color-Schemes](https://github.com/mbadolato/iTerm2-Color-Schemes) |
| `-Distro 'Ubuntu-24.04'` | Otra distro de WSL (`wsl --list --online`) |
| `-UseSystemTerminal` | En vez de instalar la app aparte, configura el Windows Terminal de Windows (y añade el estilo a tu perfil de PowerShell) |
| `-NoDesktopShortcut` | Sin acceso directo en el escritorio |
| `-SkipPackages` `-SkipFonts` `-SkipWSL` `-SkipTerminal` `-SkipPowerShellProfile` | Saltar pasos |

Requisitos: Windows 11. La app trae la última versión de Windows Terminal (1.22+, necesaria para Sixel y Broadcast Input).
**Para actualizar la app**, ciérrala y vuelve a ejecutar el instalador: descarga la versión nueva y conserva tu configuración.

---

## Funciones de iTerm2 → su equivalente en Windows

| iTerm2 (macOS) | iTerm-W11 (Windows 11) | Cómo |
|---|---|---|
| **Hotkey Window** (terminal desplegable) | ✅ Modo Quake (con la app abierta, como iTerm2) | `Alt` + `º` (tecla a la izquierda del 1) |
| **Split Panes** | ✅ Paneles que heredan el directorio | `Ctrl+Alt+D` / `Ctrl+Alt+Shift+D` |
| Maximizar panel | ✅ Zoom de panel | `Ctrl+Shift+Enter` |
| Navegar paneles | ✅ | `Alt+←↑→↓`, `Ctrl+Alt+[` / `]` |
| **Broadcast Input** (escribir en todos los paneles) | ✅ | `Ctrl+Alt+I` |
| **Shell Integration**: marcas de prompt | ✅ OSC 133 (marcas en la barra de scroll) | `Ctrl+Shift+↑` / `↓` |
| Shell Integration: directorio actual | ✅ OSC 9;9 (paneles/pestañas nuevas en la misma carpeta) | automático |
| **Paste History / Autocomplete** (`⌘⇧H`, `⌘;`) | ✅ Historial de comandos + autosugerencias de zsh + fzf | `Ctrl+Shift+H`, `→`, `Ctrl+R` |
| Historial del portapapeles | ✅ Historial de Windows | `Win+V` |
| **Find** (búsqueda en el scrollback) | ✅ | `Ctrl+Shift+F` |
| **Open Quickly** / menú de comandos | ✅ Paleta de comandos | `Ctrl+Shift+P` |
| Limpiar buffer (`⌘K`) | ✅ | `Ctrl+Shift+K` |
| Save Contents… | ✅ Exportar texto | `Ctrl+Shift+S` |
| Copy on selection | ✅ activado | seleccionar |
| Focus follows mouse | ✅ activado | — |
| **Inline images** (`imgcat`) | ✅ Sixel | `imgcat foto.png`, `imgls` |
| **Utilities** (`it2copy`, `it2dl`, `it2ul`, `it2setcolor`, `it2attention`, `it2check`) | ✅ reescritas para Windows | ver abajo |
| **Badges** | ≈ Título de pestaña | `it2title "texto"` |
| Notificaciones / alertas al terminar | ✅ Notificación de Windows + parpadeo de la barra de tareas al terminar un comando de más de 30 s | automático, `it2notify` |
| **Profiles** | ✅ Perfiles de Windows Terminal | menú ▾ |
| Perfiles SSH / *Open Profiles* (`⌘O`) | ✅ Quick connect (IP/usuario/contraseña) + agenda editable con iconos en el menú ▾ | `Ctrl+Shift+O`, `machines` |
| **Dynamic Profiles** | ✅ JSON Fragments | [`fragments/`](fragments/) |
| **Color Presets / importar `.itermcolors`** | ✅ Conversor incluido | `windows\convert-itermcolors.ps1` |
| **Window Arrangements** | ✅ Restaura ventanas y paneles al abrir + layouts por línea de comandos | [`layouts/dev.cmd`](layouts/dev.cmd) |
| Unlimited scrollback | ≈ 100.000 líneas | — |
| Fondo / transparencia | ✅ Fondo sólido `#181818` (como Claude Code), configurable | `itw background` |
| Status bar | ≈ prompt derecho de Powerlevel10k (git, hora, tiempo de ejecución…) | `p10k configure` |
| Ligaduras, emoji, GPU | ✅ nativo en Windows Terminal | — |
| Natural text editing (`⌥←`, `⌥→`) | ✅ | `Alt/Ctrl + ←/→`, `Ctrl+Backspace` |
| Cmd+clic en URL | ✅ | `Ctrl+clic` |
| `open`, `pbcopy`, `pbpaste` de macOS | ✅ | iguales |
| tmux | ✅ tmux instalado + plugin de OMZ | `tmux` |
| **tmux integration** (`tmux -CC`) | ❌ Windows Terminal no lo soporta | usa tmux normal o los paneles de WT |
| **Triggers** (acciones con regex sobre la salida) | ❌ sin equivalente | — |
| Instant Replay / Captured Output / Toolbelt | ❌ sin equivalente | `script` o `asciinema` para grabar |
| Python API / AI Chat | ❌ sin equivalente | — |

### Utilidades (`itw help` dentro de zsh)

| Comando | Qué hace |
|---|---|
| `imgcat [-W ancho] archivo` | Muestra imágenes en la terminal (Sixel vía `chafa`). También `cat x.png \| imgcat` |
| `imgls [dir]` | Lista imágenes con miniatura |
| `it2copy` · `pbcopy` | Copia al portapapeles de Windows con OSC 52 (funciona también por **SSH** y dentro de tmux) |
| `it2paste` · `pbpaste` | Imprime el portapapeles de Windows |
| `it2dl [-o] archivo…` | Copia archivos a tu carpeta **Descargas** de Windows (`-o` lo muestra en el Explorador) |
| `it2ul [-d destino] [ruta]` | Abre el **selector de archivos de Windows** y copia lo elegido al directorio actual |
| `it2notify "Título" "Mensaje"` | Notificación nativa de Windows (p. ej. `make; it2notify Listo`) |
| `it2attention [msg]` | Hace parpadear la pestaña y la barra de tareas |
| `it2title "texto"` | Pone el título de la pestaña |
| `it2setcolor bg 1e1e2e fg cdd6f4 red ff5555` · `it2setcolor reset` | Cambia colores de la sesión al vuelo |
| `it2check` | ¿Estoy dentro de Windows Terminal? |
| `open ruta\|url` | Abre con la aplicación de Windows |
| `itw update` · `itw doctor` | Actualiza todo · Diagnostica la instalación |

### SSH Machines (agenda de conexiones)

Todo lo que se ve dentro de la app está en inglés. En el menú **▾ → 🔌 SSH Machines**:

- **⚡ Quick connect…** (`Ctrl+Shift+O`, como `⌘O` de iTerm2): un formulario con **IP, usuario, contraseña y puerto**;
  Enter y estás dentro. Si rellenas **"Save as"**, la máquina queda guardada y se instala tu clave SSH
  automáticamente: la próxima vez, un clic en el menú y entras **sin contraseña**.
  Si la contraseña o la IP están mal, te avisa y vuelve al formulario con los datos ya puestos.
- **✏️ Manage machines…**: lista de tus máquinas para **editar** (nombre, descripción, IP, usuario, puerto,
  icono, color de pestaña), **borrar**, **conectar** o **añadir** nuevas.
- Debajo, cada máquina guardada con su **icono**: un clic abre una pestaña ya conectada (con su color).

La contraseña nunca se guarda en disco (se usa una vez, con `sshpass`). Desde zsh:

```bash
machines quick            # formulario de conexión rápida
machines manage           # gestor visual (añadir / editar / borrar / conectar)
machines                  # buscador de las guardadas (fzf)
machines add raspberry pi@192.168.1.50 -d "Living room Pi" -i 🍓 -c green
machines list · machines edit NAME · machines rm NAME · machines key NAME
```

Las máquinas también quedan en `~/.ssh/config`, así que `ssh raspberry`, `scp archivo raspberry:` y el autocompletado
funcionan. (`maquinas` sigue funcionando como nombre antiguo.)

### Oh My Zsh: plugins incluidos

`git` · `sudo` (Esc Esc) · `extract` · `colored-man-pages` · `command-not-found` · `copypath` · `copyfile` ·
`web-search` · **`zsh-autosuggestions`** · **`zsh-syntax-highlighting`** · `history-substring-search` (↑/↓) ·
`zsh-completions` · `fzf` (Ctrl+R, Ctrl+T, Alt+C) · `zoxide` (`z carpeta`) · `tmux`.
Además `eza` (un `ls` con iconos) y `bat` (un `cat` con colores), si tu Ubuntu los trae.

### Pestañas de PowerShell

En el menú ▾ de la app hay un perfil **PowerShell (Oh My Posh)**: PowerShell 7 con el mismo estilo: **Oh My Posh** con el tema
`powerlevel10k_rainbow`, autosugerencias del historial (PSReadLine), `z` (zoxide), `Ctrl+R` con fzf y los alias
`open` / `pbcopy` / `pbpaste`. Escribe `zsh` para saltar a WSL.

---

## Personalización

- **Fondo de la app:** `#181818` sólido (como Claude Code). Cámbialo con `itw background '#1e1e2e'` o vuelve al del esquema con `itw background scheme`.
- **Prompt:** `itw prompt rainbow` (por defecto) · `classic` · `lean` · `pure`, o `itw prompt wizard` (= `p10k configure`) para ajustarlo pregunta a pregunta
- **Colores del prompt:** `itw prompt colors` muestra los 256 colores con su número; `itw prompt color dir 31` cambia el fondo de la carpeta
  (segmentos: `os dir git git-modified duration time user ok error`; un 2º número cambia el color del texto). `itw prompt color vivid` = colores vivos de Rainbow (carpeta celeste, git verde, tiempo amarillo). `itw prompt color reset` lo deshace.
- **Tus alias/variables de zsh:** `~/.zshrc.local` (el `~/.zshrc` se regenera al reinstalar)
- **Notificaciones de comandos largos:** `export ITW_NOTIFY_AFTER=60` (segundos; `0` las desactiva) en `~/.zshrc.local`
- **Cambiar de esquema:** vuelve a ejecutar el instalador con `-ColorScheme 'Tokyo Night'`, o elige uno en Configuración → Perfiles → Apariencia
- **Traer tu tema del Mac:** en iTerm2 → *Settings › Profiles › Colors › Color Presets… › Export*, y luego:
  ```powershell
  pwsh .\windows\convert-itermcolors.ps1 '.\MiTema.itermcolors'
  .\install.ps1 -ColorScheme 'MiTema' -SkipWSL
  ```
- **Atajos:** en la app, Configuración (`Ctrl+,`) → Acciones (los de iTerm-W11 empiezan por `User.itw.`).

## Compilar el instalador (Setup.exe) en tu PC

```powershell
git clone https://github.com/mfontenlamiro/iTerm-W11.git
cd iTerm-W11
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

`build.ps1` instala NSIS con `winget` si no lo tienes, compila `installer\iTerm-W11.nsi` y abre el Explorador con
`dist\iTerm-W11-Setup-<versión>.exe`. La versión sale del archivo `VERSION`.

El instalador se compila **siempre en local**: no se publican *Releases* en GitHub.

## Estructura

```
install.ps1                     instalador principal (Windows PowerShell 5.1+)
build.ps1                       compila el instalador gráfico (dist\iTerm-W11-Setup-<versión>.exe)
installer/iTerm-W11.nsi         script del instalador (NSIS)
bootstrap.ps1                   instalación en una línea
windows/configure-terminal.ps1  escribe la config "tipo iTerm2" (en la app, o en el Terminal de Windows con -UseSystemTerminal)
windows/powershell-profile.ps1  perfil de PowerShell 7
windows/convert-itermcolors.ps1 .itermcolors → esquema de Windows Terminal
windows/uninstall.ps1           deshace la configuración
schemes/                        esquemas de color incluidos
assets/                         icono de la app
wsl/setup-zsh.sh                instala zsh + Oh My Zsh + P10k + plugins en WSL
wsl/zshrc                       ~/.zshrc
wsl/zsh/iterm-w11.zsh           Shell Integration con Windows Terminal + hábitos de macOS
wsl/bin/                        imgcat, imgls, it2copy, it2paste, it2dl, it2ul, it2notify, itw, machines, ...
docs/PROYECTO.md                documento completo del proyecto
fragments/                      ejemplo de "Dynamic Profiles"
layouts/                        ejemplo de "Window Arrangement"
```

## Problemas frecuentes

- **Se ven cuadrados en vez de iconos** → la fuente del perfil debe ser `MesloLGS NF`. Cierra y abre la app tras instalarla.
- **`imgcat` muestra bloques en vez de la foto** → actualiza la app (cierra y vuelve a ejecutar el instalador).
- **La Hotkey Window no aparece** → la app tiene que estar abierta (igual que iTerm2 en el Mac).
- **`wsl --install` falla o no arranca Ubuntu** → activa la virtualización en la BIOS, reinicia y vuelve a ejecutar el instalador.
- **`$'\r': command not found`** → el repo se clonó con finales de línea CRLF; vuelve a clonar con `git clone -c core.autocrlf=false …` (el instalador ya intenta corregirlo).
- **Algo raro** → `itw doctor` dentro de zsh.

## Desinstalar

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\uninstall.ps1
```

Borra la app iTerm-W11 y sus accesos directos y restaura tu `.zshrc` anterior. No desinstala PowerShell 7 ni WSL/Ubuntu
(para borrar Ubuntu: `wsl --unregister Ubuntu`).

---

*iTerm-W11 no es un port de iTerm2 ni está afiliado a él: es una configuración de herramientas de Windows
(Windows Terminal, WSL) y de código abierto (Oh My Zsh, Powerlevel10k…) para tener una experiencia equivalente.*
