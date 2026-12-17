# iTerm-W11 — Documento del proyecto

> El combo clásico de macOS **iTerm2 + Oh My Zsh + Powerlevel10k**, recreado en **Windows 11**.

| | |
|---|---|
| **Versión** | 1.0.1 (archivo [`VERSION`](../VERSION)) |
| **Repositorio** | https://github.com/mfontenlamiro/iTerm-W11 (rama principal: `main`) |
| **Plataforma** | Windows 11 (build 22000+) con WSL2 |
| **Idioma de la app** | Inglés (la documentación está en español) |
| **Licencias de terceros** | Windows Terminal (MIT, Microsoft), Oh My Zsh (MIT), Powerlevel10k (MIT), NSIS (zlib) |

---

## 1. Qué es

iTerm-W11 instala y configura en Windows 11 un terminal que se siente como **iTerm2 en el Mac**:

- Una **app propia, "iTerm-W11"**, con su icono y su acceso directo, **separada del Terminal de Windows**
  (igual que en macOS conviven Terminal.app e iTerm2). Por dentro es una copia *portable* del
  Windows Terminal oficial de Microsoft, con una configuración al estilo iTerm2.
- **WSL2 + Ubuntu** con **zsh + Oh My Zsh + Powerlevel10k** (estilo *Rainbow*) y los plugins clásicos.
- Las **utilidades de iTerm2** (`imgcat`, `it2copy`, `it2dl`, `it2ul`…) reescritas para Windows.
- **SSH Machines**: conexión rápida por SSH con formulario (IP / usuario / contraseña) y una agenda de
  máquinas con iconos, colores y gestor visual.

No es un port de iTerm2 ni está afiliado a él: es una integración de herramientas existentes
(Windows Terminal, WSL, Oh My Zsh, Powerlevel10k…) más código propio que las une.

---

## 2. Arquitectura

```
┌──────────────────────────── Windows 11 ─────────────────────────────┐
│                                                                     │
│  App "iTerm-W11"  (%LOCALAPPDATA%\Programs\iTerm-W11\app)           │
│  = Windows Terminal portable + settings.json estilo iTerm2          │
│    · fondo #181818 · Hotkey Window (Alt+º) · paneles · broadcast    │
│    · menú ▾ → 🔌 SSH Machines (Quick connect, Manage, máquinas)     │
│        │                                │                           │
│        ▼                                ▼                           │
│  Pestaña "zsh (Oh My Zsh)"       Pestaña "PowerShell (Oh My Posh)"  │
│        │ wsl.exe -d Ubuntu              pwsh + powershell-profile   │
│ ┌──────┼──────────────── WSL2 · Ubuntu ────────────────────────┐    │
│ │      ▼                                                       │    │
│ │  zsh + Oh My Zsh + Powerlevel10k (Rainbow)                   │    │
│ │  ~/.iterm-w11/zsh/iterm-w11.zsh  ← integración con el terminal│    │
│ │  ~/.iterm-w11/bin/  imgcat · it2* · itw · machines           │    │
│ │                         │                                    │    │
│ │                         └─► escribe el settings.json de la   │    │
│ │                             app (menú SSH, fondo) vía /mnt/c │    │
│ └──────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────┘
```

**Piezas y responsabilidades:**

| Pieza | Dónde corre | Qué hace |
|---|---|---|
| `iTerm-W11-Setup.exe` | Windows | Instalador gráfico (NSIS). Copia los archivos, lanza `install.ps1`, registra el desinstalador. |
| `install.ps1` | Windows PowerShell 5.1 | Orquesta todo: winget, fuente, WSL, app portable, configuración, accesos directos. |
| `windows/configure-terminal.ps1` | PowerShell 7 | Fusiona la configuración estilo iTerm2 en el `settings.json` (perfiles, esquemas, atajos, tema). |
| `wsl/setup-zsh.sh` | Ubuntu (bash) | Instala paquetes, Oh My Zsh, Powerlevel10k, plugins y las utilidades. |
| `wsl/zsh/iterm-w11.zsh` | zsh | *Shell Integration*: marcas de prompt, directorio actual, alertas, alias de macOS. |
| `wsl/bin/machines` | Ubuntu (Python 3) | Agenda SSH, Quick connect, gestor visual; mantiene el menú de la app y el fondo. |
| `wsl/bin/itw` | Ubuntu (bash) | Ayuda, `update`, `doctor`, estilo y colores del prompt, fondo. |

---

## 3. Instalación

### Opción A — Instalador gráfico (recomendada)

1. Compila el instalador en tu PC (ver [Compilar el instalador](#compilar-el-instalador)) y ejecuta
   **`dist\iTerm-W11-Setup-<versión>.exe`**. No se publican *Releases* en GitHub.
   El instalador no está firmado: si SmartScreen avisa, **Más información → Ejecutar de todas formas**.
2. Asistente: *Welcome → Components → Install → Finish*. Componentes:
   - **iTerm-W11** (obligatorio)
   - **Desktop shortcut**
   - **Right-click menu (Open in iTerm-W11 / PowerShell)**
   - **Open as tabs in one window** (sin marcar: una ventana nueva cada vez)
   - **PowerShell tab with Oh My Posh**
   - **All ~450 iTerm2 color schemes** (opcional)
3. Se abre una **consola** que hace el trabajo. La primera vez:
   - acepta el aviso de administrador (sólo para instalar WSL);
   - crea tu **usuario y contraseña de Linux** y escribe `exit` cuando veas el prompt;
   - escribe tu contraseña de Linux cuando la pida `sudo`.
4. Si Windows necesita **reiniciar** (primera instalación de WSL), el instalador lo ofrece y
   **continúa solo** al volver a iniciar sesión (clave `RunOnce`).

Se instala **por usuario** en `%LOCALAPPDATA%\Programs\iTerm-W11` y aparece en
**Configuración → Aplicaciones → iTerm-W11** para desinstalarlo.

### Opción B — Una línea en PowerShell (sin .exe)

```powershell
irm https://raw.githubusercontent.com/mfontenlamiro/iTerm-W11/HEAD/bootstrap.ps1 | iex
```

Descarga el repositorio como `.zip` (no necesita Git) y ejecuta `install.ps1`.

### Opción C — Desde un clon del repositorio

```powershell
git clone https://github.com/mfontenlamiro/iTerm-W11.git
cd iTerm-W11
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

**Opciones de `install.ps1`:** `-ColorScheme <nombre>`, `-AllSchemes`, `-Distro <distro>`,
`-UseSystemTerminal` (configura el Terminal de Windows en vez de la app aparte), `-NoDesktopShortcut`, `-NoContextMenu`, `-WindowMode tabs|new`,
`-SkipPackages`, `-SkipFonts`, `-SkipWSL`, `-SkipTerminal`, `-SkipPowerShellProfile`, `-PauseAtEnd`.

**Códigos de salida:** `0` terminado · `3010` hay que reiniciar Windows · `1` error.

### Actualizar

Dentro de zsh, en la app:

```bash
itw update
```

Descarga la última versión de iTerm-W11 desde GitHub, actualiza Oh My Zsh, Powerlevel10k, los plugins
y Ubuntu, y vuelve a aplicar el menú SSH y el fondo. La app portable de Windows Terminal se actualiza
volviendo a ejecutar el instalador (conserva tu configuración).

---

## 4. Uso

### 4.1 Atajos de teclado (equivalencias con iTerm2)

| iTerm2 (Mac) | iTerm-W11 | Acción |
|---|---|---|
| Hotkey Window | `Alt` + `º` (tecla a la izquierda del 1) | Terminal desplegable (con la app abierta) |
| `⌘D` / `⌘⇧D` | `Ctrl+Alt+D` / `Ctrl+Alt+Shift+D` | Dividir panel (en la misma carpeta) |
| `⌘[` / `⌘]` | `Ctrl+Alt+[` / `Ctrl+Alt+]` · `Alt+flechas` | Moverse entre paneles |
| `⌘⇧↩` | `Ctrl+Shift+Enter` | Maximizar panel |
| `⌘⌥I` | `Ctrl+Alt+I` | Broadcast Input (escribir en todos los paneles) |
| `⌘⇧↑` / `⌘⇧↓` | `Ctrl+Shift+↑` / `Ctrl+Shift+↓` | Saltar al comando anterior / siguiente |
| Paste History | `Ctrl+Shift+H` | Historial de comandos |
| `⌘K` | `Ctrl+Shift+K` | Limpiar la pantalla |
| Save Contents | `Ctrl+Shift+S` | Exportar el texto |
| `⌘O` | `Ctrl+Shift+O` | **Quick SSH connect** |
| `⌘F` | `Ctrl+Shift+F` | Buscar |
| Open Quickly | `Ctrl+Shift+P` | Paleta de comandos |

Además: copiar al seleccionar, el foco sigue al ratón, restauración de ventanas y pestañas,
`Ctrl+clic` en URLs.

### 4.2 SSH Machines

En la app: **▾ → 🔌 SSH Machines**

- **⚡ Quick connect…** (`Ctrl+Shift+O`): formulario con *IP / host, User, Password, Port* y
  *Save as* (opcional). Enter y conectas. Con *Save as*, la máquina se guarda **y se instala tu clave
  SSH** usando esa contraseña: la próxima vez entras sin contraseña. Si la contraseña o la IP fallan,
  avisa y vuelve al formulario con los datos puestos.
- **✏️ Manage machines…**: lista de máquinas guardadas → **Edit** (nombre, descripción, IP, usuario,
  puerto, contraseña opcional para instalar la clave, icono y color de pestaña), **Delete** (con
  confirmación), **Connect** y **➕ Add a new machine**.
- Debajo, **cada máquina con su icono**: un clic abre una pestaña ya conectada, con su color.
- La pestaña muestra **el nombre de la máquina** durante toda la sesión (se filtran los títulos que
  envía el servidor; `export ITW_REMOTE_TITLE=1` lo desactiva).
- La **contraseña nunca se guarda en disco**: se pasa una sola vez a `sshpass` por variable de entorno.

Desde zsh:

```bash
machines quick                      # formulario de conexión rápida
machines manage                     # gestor visual
machines                            # buscador de las guardadas (fzf)
machines add raspberry pi@192.168.1.50 -d "Living room Pi" -i 🍓 -c green
machines list | edit NAME | rm NAME | key NAME | connect NAME | sync | help
```

Las máquinas quedan también en `~/.ssh/config`: `ssh raspberry`, `scp archivo raspberry:`, VS Code
Remote y el autocompletado funcionan con el nombre. (`maquinas` sigue funcionando como alias antiguo.)

### 4.3 Utilidades estilo iTerm2 (`itw help`)

| Comando | Qué hace |
|---|---|
| `imgcat [-W ancho] archivo` | Muestra imágenes en la terminal (Sixel, vía `chafa`) |
| `imgls [dir]` | Lista imágenes con miniatura |
| `it2copy` / `pbcopy` | Copia al portapapeles de Windows (OSC 52; funciona por SSH y en tmux) |
| `it2paste` / `pbpaste` | Pega el portapapeles de Windows |
| `it2dl [-o] archivo…` | Copia a la carpeta Descargas de Windows |
| `it2ul [-d destino] [ruta]` | Abre el selector de archivos de Windows y copia aquí |
| `it2notify "Título" "Mensaje"` | Notificación nativa de Windows |
| `it2attention [msg]` | Parpadeo de la pestaña / barra de tareas |
| `it2title "texto"` | Título de la pestaña (≈ Badges) |
| `it2setcolor bg 1e1e2e …` / `reset` | Cambia colores de la sesión al vuelo |
| `it2check` | ¿Estoy dentro de Windows Terminal? |
| `open ruta\|url` | Abre con la aplicación de Windows |

### 4.4 Prompt, colores y fondo

```bash
itw prompt rainbow | classic | lean | pure | wizard   # estilo de Powerlevel10k
itw prompt colors                                     # paleta de 256 colores con su número
itw prompt color dir 31                               # color de un segmento (os dir git git-modified duration time user ok error)
itw prompt color vivid                                # colores vivos de Rainbow (celeste / verde / amarillo)
itw prompt color reset
itw background claude | '#1e1e2e' | scheme            # fondo de la app (#181818 por defecto)
itw window tabs | new                                 # al abrir la app otra vez: pestaña en la ventana abierta o ventana nueva
```

Los comandos anteriores al actual se muestran compactos (`❯ comando`, *transient prompt*) para que no
se descoloquen al cambiar el tamaño de la ventana.

### 4.5 Otras funciones automáticas

- **Alertas**: si un comando tarda más de 30 s → parpadeo + notificación de Windows
  (`ITW_NOTIFY_AFTER=60` en `~/.zshrc.local` para cambiarlo; `0` lo desactiva).
- **Pestaña PowerShell (Oh My Posh)**: prompt tipo Powerlevel10k, autosugerencias, `z`, `Ctrl+R` con fzf.
- **Menú del botón derecho**: en el Explorador, clic derecho sobre una carpeta, dentro de una carpeta o
  sobre una unidad → **Open in iTerm-W11** abre la app (pestaña zsh) en esa carpeta, y **Open PowerShell here
  in iTerm-W11** abre PowerShell en esa carpeta **como pestaña nueva** de la ventana abierta (o abre la app).
  Usa la pestaña *PowerShell (Oh My Posh)* si se instaló; si no, *Windows PowerShell*. En Windows 11 está en
  **Mostrar más opciones** (`Shift+F10`): el menú nuevo sólo admite apps empaquetadas y firmadas.
- **Pestaña MSYS2 UCRT64**: si MSYS2 está instalado (`C:\msys64`, scoop…), el instalador añade al menú ▾ la
  misma consola UCRT64 (bash con pacman, gcc, make, git…), pero dentro de la app en vez de en mintty.
  Otra carpeta: `-Msys2Root D:\msys64` en `configure-terminal.ps1`; `-Msys2Root none` la quita.
- **Plugins de Oh My Zsh**: git, sudo, extract, colored-man-pages, command-not-found, copypath, copyfile,
  web-search, zsh-autosuggestions, zsh-syntax-highlighting, history-substring-search, zsh-completions,
  fzf, zoxide, tmux. Además `eza` (ls con iconos) y `bat`.
- **GitHub sin contraseñas**: `itw github` instala GitHub CLI (`gh`), inicia sesión una vez en el
  navegador y configura git para usar esa sesión: `push`, `pull` y `clone` dejan de pedir usuario y
  contraseña. (GitHub no acepta la contraseña de la cuenta en git, sólo tokens.)
- **Contraseñas visibles como `*`**: el prompt de usuario / contraseña de git (https) muestra un `*` por
  carácter (`itw-askpass`, vía `GIT_ASKPASS`; Backspace borra, Ctrl+U vacía).
- **Diagnóstico**: `itw doctor`.

---

## 5. Dónde se guarda cada cosa

### Windows

| Ruta | Contenido |
|---|---|
| `%LOCALAPPDATA%\Programs\iTerm-W11\app\` | Windows Terminal portable (`.portable`) |
| `…\app\settings\settings.json` | Configuración de la app (perfiles, atajos, menú SSH, tema) |
| `…\setup\` | Archivos del instalador (scripts, esquemas, utilidades) |
| `…\Uninstall iTerm-W11.exe`, `version.txt`, `iterm-w11.ico` | Desinstalador, versión de Windows Terminal, icono |
| `%APPDATA%\Microsoft\Windows\Start Menu\Programs\iTerm-W11.lnk` | Acceso directo del menú Inicio (y otro en el escritorio) |
| `%USERPROFILE%\.iterm-w11\install.log` | Registro de la última instalación |
| `%USERPROFILE%\.iterm-w11\powershell-profile.ps1` | Perfil de la pestaña PowerShell (no toca tu `$PROFILE`) |
| `%LOCALAPPDATA%\Microsoft\Windows\Fonts\MesloLGS NF *.ttf` | Fuente (instalada por usuario) |
| `HKCU\…\Uninstall\iTerm-W11` | Entrada en *Aplicaciones* |
| `HKCU\Software\Classes\{Directory,Directory\Background,Drive}\shell\iTerm-W11[-PowerShell]` | Menú del botón derecho |

### Ubuntu (WSL)

| Ruta | Contenido |
|---|---|
| `~/.zshrc` | Generado por iTerm-W11 (se regenera al actualizar) |
| `~/.zshrc.local` | **Tus** ajustes personales (no se toca) |
| `~/.p10k.zsh` | Estilo de Powerlevel10k |
| `~/.iterm-w11/bin`, `lib`, `zsh` | Utilidades e integración |
| `~/.iterm-w11/maquinas.json` | Máquinas SSH guardadas |
| `~/.iterm-w11/rapida.json` | Última IP / usuario / puerto del Quick connect (sin contraseña) |
| `~/.iterm-w11/prompt-colors.zsh`, `background` | Tus colores del prompt y fondo |
| `~/.ssh/config.d/iterm-w11.conf` | Bloques `Host` generados (incluido desde `~/.ssh/config`) |
| `~/.ssh/id_ed25519` | Tu clave SSH (creada la primera vez que se instala una clave) |

---

## 6. Decisiones técnicas

| Decisión | Por qué |
|---|---|
| **App aparte (Windows Terminal portable)** | El usuario quería algo separado del Terminal de Windows, como iTerm2 junto a Terminal.app. El zip oficial de Microsoft + un archivo `.portable` guarda la configuración junto al `.exe` y no toca nada del sistema. |
| **WSL2 + Ubuntu** | zsh y Oh My Zsh son de Unix; WSL da un Linux real dentro de Windows, que es lo más fiable para el combo completo. |
| **Hotkey `Alt+º`** | `Win+º` ya lo usa el Terminal de Windows; se usa el código de tecla `sc(41)`, que funciona con cualquier distribución de teclado. |
| **`Invoke-Native` en `install.ps1`** | En Windows PowerShell 5.1, con `ErrorActionPreference = Stop`, cualquier texto en *stderr* de un programa externo (wsl, winget) se vuelve un error fatal. |
| **`wsl --install -d` sin `--no-launch`** | Con `--no-launch` algunas versiones dejan la distro sin registrar (`WSL_E_DISTRO_NOT_FOUND`). |
| **Código de salida 3010 + `RunOnce`** | Para que el instalador continúe solo después del reinicio que pide WSL la primera vez. |
| **Shell Integration (OSC 133 y OSC 9;9)** | Marcas de prompt (saltar entre comandos, historial) y paneles nuevos en la misma carpeta. |
| **Transient prompt** | Windows Terminal reajusta el texto antiguo al cambiar el tamaño de la ventana y los prompts completos se descolocaban. |
| **Formularios con `dialog`** | Rápidos, dentro de la misma pestaña, manejables con teclado. Tema propio (`wsl/lib/dialogrc`) sin negrita en texto negro (Windows Terminal lo pinta gris) y con fondo `DEFAULT`. |
| **`sshpass` por variable de entorno** | La contraseña no aparece en la lista de procesos ni se escribe en disco. |
| **Filtro de títulos (OSC 0/1/2) en una pseudo-terminal** | Muchos servidores cambian el título en cada prompt; así la pestaña mantiene el nombre de la máquina. El resto de secuencias pasa intacto. |
| **Colores del prompt con números fijos (256)** | Los colores de Rainbow dependen del esquema; `vivid` los fija para que se vean igual siempre. |
| **Emoji sin selector de variación (U+FE0F) en `dialog`** | Ese carácter invisible rompe el cálculo de anchos y cortaba títulos y textos. |
| **NSIS para el instalador** | Gratuito, compila también desde Linux, instalador pequeño (~240 KB) por usuario. |
| **Compilación local, sin *Releases*** | El instalador se compila en el PC con `build.ps1`; no se publica ningún `.exe` en GitHub. |

---

## 7. Desarrollo

### Estructura del repositorio

```
install.ps1                     instalador principal (Windows PowerShell 5.1+)
bootstrap.ps1                   instalación en una línea (descarga el .zip del repo)
build.ps1                       compila el instalador gráfico → dist\iTerm-W11-Setup-<versión>.exe
VERSION                         versión del proyecto
installer/iTerm-W11.nsi         script del instalador (NSIS)
windows/configure-terminal.ps1  escribe la config estilo iTerm2 en settings.json
windows/powershell-profile.ps1  perfil de la pestaña PowerShell (Oh My Posh, PSReadLine, fzf, zoxide)
windows/convert-itermcolors.ps1 convierte un .itermcolors de iTerm2 en esquema de Windows Terminal
windows/uninstall.ps1           desinstalación (usada también por el desinstalador gráfico)
wsl/setup-zsh.sh                instala zsh + Oh My Zsh + Powerlevel10k + plugins + utilidades
wsl/zshrc                       plantilla de ~/.zshrc
wsl/zsh/iterm-w11.zsh           Shell Integration + alertas + hábitos de macOS + autocompletado
wsl/bin/                        imgcat, imgls, it2*, itw, machines (+ alias maquinas)
wsl/lib/common.sh, dialogrc     funciones compartidas y tema de los formularios
schemes/                        esquemas de color incluidos (iTerm2 Default, Dracula, Tokyo Night, Catppuccin Mocha)
assets/                         icono de la app (.ico / .png)
fragments/, layouts/            ejemplos de "Dynamic Profiles" y "Window Arrangements"
docs/PROYECTO.md                este documento
```

### Compilar el instalador

En Windows (PowerShell):

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

Desde una terminal bash (MSYS2, Git Bash) usa barras normales: `-File ./build.ps1`.

`build.ps1` instala NSIS con `winget` si falta, compila `installer\iTerm-W11.nsi` y abre el Explorador
con el `.exe`. En Linux: `sudo apt install nsis` y `mkdir -p dist && cd installer && makensis iTerm-W11.nsi`.

### Sacar una versión nueva

El instalador se compila **siempre en local, en el PC**. **No se suben *Releases* a GitHub** ni se
publica el `.exe` en ningún sitio (`dist/` está en `.gitignore`).

1. Sube el número en `VERSION` (p. ej. `1.0.2`) y añade la línea al historial.
2. Haz `git pull` en el PC y compila con `build.ps1` → `dist\iTerm-W11-Setup-1.0.2.exe`.
3. Ejecuta ese `.exe` para instalar o actualizar (conserva la configuración).
4. Dentro de zsh, `itw update` trae los scripts de `main` (no depende de *Releases*).

### Convenciones

- `main` es la rama por defecto: `bootstrap.ps1` e `itw update` descargan siempre su último estado.
- Los archivos de Linux (`wsl/**`, `*.sh`, `*.zsh`) llevan finales de línea **LF**; los `.ps1`, **CRLF**
  con BOM UTF-8 (necesario para los acentos en Windows PowerShell 5.1). `VERSION` siempre LF.
- Todo lo visible dentro de la app está en **inglés**; los comentarios y la documentación, en español.

### Cómo se ha probado

Los scripts se probaron en Linux con PowerShell 7 y zsh reales:

- análisis sintáctico de todos los `.ps1`;
- fusión del `settings.json` con archivos reales (con comentarios, formatos antiguo y moderno, vacío) y
  desinstalación que lo restaura byte a byte;
- `setup-zsh.sh` completo como usuario normal con `sudo`, con archivos CRLF simulados;
- sesiones interactivas de zsh en una pseudo-terminal: marcas OSC 133, OSC 9;9, alertas, atajos de
  teclado, autocompletado, colores del prompt;
- formularios `dialog` conducidos con teclas reales y "fotografiados" con un emulador de terminal;
- conexiones SSH reales contra un servidor `sshd` de prueba: contraseña correcta e incorrecta,
  instalación de la clave, reconexión sin contraseña, título de la pestaña, tamaño de ventana.

**No probado en Windows real** desde el entorno de desarrollo: el asistente gráfico, `winget`, la
instalación de WSL y el reinicio, los accesos directos `.lnk` y la apariencia final en Windows Terminal.
Eso se ha ido validando en el PC del usuario.

---

## 8. Limitaciones conocidas

- Funciones de iTerm2 **sin equivalente** en Windows Terminal: integración con tmux (`tmux -CC`),
  *Triggers*, *Instant Replay*, *Captured Output*, *Toolbelt*, API de Python, AI Chat.
- La **Hotkey Window** sólo funciona con la app abierta (igual que iTerm2).
- El instalador **no está firmado**: SmartScreen muestra un aviso la primera vez.
- La app portable de Windows Terminal **no se actualiza sola**: hay que volver a ejecutar el instalador.
- Sólo distribuciones con `apt` (Ubuntu, Debian) se configuran automáticamente.
- No hay *Releases* en GitHub: el `.exe` sólo existe en el PC donde se compila con `build.ps1`.

---

## 9. Historial

| Fecha | Cambio |
|---|---|
| 2026-11-30 | Primera versión: instalador PowerShell, WSL + zsh + Oh My Zsh + Powerlevel10k, configuración de Windows Terminal estilo iTerm2, utilidades `it2*` |
| 2026-11-30 | Correcciones tras las pruebas (perfiles, `.itermcolors`, apt, fzf); `bootstrap.ps1` sin Git |
| 2026-11-30 | Compatibilidad con Windows PowerShell 5.1 (`stderr` no fatal) e instalación estándar de WSL |
| 2026-11-30 | **App independiente** (Windows Terminal portable) en vez de modificar el Terminal de Windows |
| 2026-11-30 | Transient prompt; `itw update` actualiza también iTerm-W11 |
| 2026-11-30 | **SSH Machines**: agenda con iconos y colores, **Quick connect** con formulario, gestor visual |
| 2026-11-30 | App en **inglés**; campos de formulario legibles |
| 2026-11-30 | Powerlevel10k **Rainbow** por defecto; `itw prompt`, colores por segmento y `vivid` |
| 2026-11-30 | La pestaña muestra el nombre de la máquina SSH durante la conexión |
| 2026-11-30 | **Instalador gráfico** (`iTerm-W11-Setup.exe`, NSIS) — v1.0.0 |
| 2026-11-30 | Fondo sólido **#181818** como Claude Code; `itw background` — v1.0.1 |
| 2026-12-03 | `build.ps1` para compilar el instalador en Windows |
| 2026-12-03 | Sin *Releases* en GitHub: el instalador se compila siempre en local, en el PC |
| 2026-12-03 | Pestaña **MSYS2 UCRT64** dentro de la app si MSYS2 está instalado |
| 2026-12-03 | **Open in iTerm-W11** en el menú del botón derecho del Explorador |
| 2026-12-03 | Opción **pestañas o ventanas nuevas** (instalador, `itw window`, `windowingBehavior`) |
| 2026-12-06 | `itw github` (login de GitHub una vez) y contraseñas de git visibles como `*` |
| 2026-12-17 | Botón derecho: **Open PowerShell here in iTerm-W11** (pestaña nueva en la ventana abierta) |
