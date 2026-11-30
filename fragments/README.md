# Dynamic Profiles → JSON Fragments

En iTerm2, los *Dynamic Profiles* son archivos JSON en `~/Library/Application Support/iTerm2/DynamicProfiles`
que crean perfiles automáticamente. Windows Terminal tiene lo mismo: los **JSON fragments**.

Copia `ssh-servers.json` (edítalo antes) a:

```
%LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\iTerm-W11\
```

y reinicia Windows Terminal: aparecerán los perfiles en el menú ▾. Cada perfil necesita un `guid` único
(genera uno con `[guid]::NewGuid()` en PowerShell).
