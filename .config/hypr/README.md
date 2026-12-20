# Hyprland

El compositor y lo que gira a su alrededor: atajos, reposo, pantalla de bloqueo y los monitores de cada máquina. Parte de los [dotfiles](../../.github/README.md).

## Archivos

Hyprland 0.57 solo lee `hyprland.lua`, que hace `require` de los módulos de `~/.config/hypr/` en orden. Los `.conf` de esta carpeta que no son de hyprlock ni de hypridle (`hyprland.conf`, `keybindings.conf`…) son de la 0.56 y se borran al cerrar la migración.

| Ruta | Qué hay |
|---|---|
| `config/` | Una sección de la configuración por archivo: `env`, `monitors`, `input`, `look` (bordes, espacios y decoración), `animations`, `misc`, `rules` (ventanas y capas, incluido el borde del modo inmersivo), `binds` (los atajos, abajo) y `autostart` ([la lista](../dotfiles/SERVICES.md#procesos-que-lanza-hyprland-no-son-servicios)) |
| `lib/` | La lógica de los atajos, un módulo por tema: `host` (elige el perfil de la máquina), `palette` (los colores de Matugen, con la paleta por defecto del repo si falta `colors.lua`), `workspaces` (workspaces y foco independientes por monitor), `windows` (todo flotante y el popup de yazi), `display` (zoom y animaciones) e `immersive` (modo inmersivo) |
| `hosts/` | Los monitores, sus roles y, si hace falta, ajustes de hardware (`config`, el mismo formato que `hl.config`), un archivo por máquina (`yt-work.lua`, `yt-home.lua`) y `default.lua`. Ver [Varias máquinas](../dotfiles/MACHINES.md#varias-máquinas) |
| `host` | **No trackeado.** Una línea con el nombre del perfil de `hosts/`, para una máquina cuyo hostname no coincide con ninguno |
| `colors.lua`, `colors.conf` | Colores de Matugen: se generan en cada máquina y **no se trackean** ([Matugen](../matugen/README.md)). Si falta `colors.lua` (un clon nuevo), `lib/palette.lua` usa `matugen/defaults/hypr-colors.lua`. `colors.conf` solo lo lee hyprlock |
| `hypridle.conf` | Reposo (abajo) |
| `hyprlock.conf`, `lock-fonts/` | Pantalla de bloqueo: [LOCKSCREEN.md](LOCKSCREEN.md) |
| `scripts/` | Los scripts (abajo) |

Para probar un cambio sin tocar la sesión: `~/.config/dotfiles/.claude/lock-harness/lua-config/check.sh` (sintaxis, `--verify-config` con cada perfil y un Hyprland 0.57 anidado; ver el README del arnés).

## Scripts

| Script | Qué hace |
|---|---|
| `machine-setup.sh` | Prepara lo propio de cada máquina que no está en git: los colores por defecto de Matugen (y, con hyprlang, el enlace `host.conf`). Lo llaman `install.sh` y el autostart |
| `start-bar.sh` | Lanza la barra de AGS de forma segura al iniciar sesión ([Barra](../ags/README.md)) |
| `lock.sh`, `lock-info.sh`, `lock-dim.sh`, `lock-font.sh` | Pantalla de bloqueo: bloqueo sin zombis, sus datos, el brillo y las tipografías ([LOCKSCREEN.md](LOCKSCREEN.md)) |
| `dpms.sh` | Enciende y apaga las pantallas para hypridle, con la sintaxis de Lua y, si el compositor es el 0.56, la de hyprlang |
| `restore-wallpaper.sh` | Arranca `awww` y pone el último wallpaper elegido |
| `wallpaperSelect.sh`, `color-swatch.py` | El selector de wallpaper y colores con Matugen (`Super + W`) |
| `binds-list.sh` | Muestra la lista de atajos (`Super + /`): lee los atajos registrados en el compositor (`hyprctl binds -j`) con la descripción de cada uno en `config/binds.lua`. `--print` la imprime |
| `wlogout.sh` | El menú de salida, centrado en el monitor con foco |

## Atajos de teclado principales

`Super + /` muestra la lista completa de atajos.

### Aplicaciones

| Tecla | Acción |
|---|---|
| `Super + Enter` | Terminal (Kitty) |
| `Super + D` | Lanzador (Rofi) |
| `Super + B` | Brave |
| `Super + Y` | Yazi en un popup flotante y centrado (75 % × 80 % del monitor); pulsarla otra vez lo **conserva**: pasa a mosaico en el workspace y deja de ser un popup temporal (`lib/windows.lua`) |
| `Super + W` | Selector de wallpaper y colores |
| `Super + V` | Historial del portapapeles |

### Ventanas

| Tecla | Acción |
|---|---|
| `Super + Q` | Cerrar ventana |
| `Super + Shift + Q` | Matar el proceso de la ventana |
| `Super + F` / `Super + M` | Pantalla completa / maximizar |
| `Super + Shift + F` | Modo inmersivo del workspace (`lib/immersive.lua`): mosaico sin gaps, sombras, esquinas redondeadas ni barra, con un borde de 1 px que solo se ve en la ventana con foco (acento; negro en las demás). Etiqueta con `immersive` las ventanas del workspace, oculta la barra con `ags request immersive` y se rehace solo al recargar Hyprland, que borra las reglas de workspace |
| `Super + T` | Alternar flotante |
| `Super + Shift + T` | Todo el workspace flotante (también las ventanas que se abran después) |
| `Super + h/j/k/l` | Mover el foco (sin salir del monitor) |
| `Super + Alt + h/j/k/l` | Intercambiar ventanas |
| `Super + Ctrl + h/j/k/l` | Redimensionar |
| `Super + Shift + J` / `Super + Shift + K` | Cambiar la orientación del split / intercambiar el split |
| `Super + arrastrar` (clic izq. / der.) | Mover / redimensionar |
| `Alt + Tab` | Ciclar ventanas |

### Workspaces y monitores

| Tecla | Acción |
|---|---|
| `Super + 1–0` | Workspace 1–10 del monitor activo |
| `Super + Shift + 1–0` | Mover ventana a ese workspace |
| `Super + Tab` | Alternar el foco entre los dos monitores principales |
| `Super + F1 / F2 / F3` | Enfocar el monitor del rol 1 / 2 / 3 (en yt-work: SAC / ASUS / laptop) |
| `Super + Shift + F1 / F2 / F3` | Mover ventana a ese monitor |
| `Super + Ctrl + W` | Reparar workspaces (si quedaron en el monitor equivocado) |
| Rueda sobre los puntos de workspace de la barra | Workspace anterior / siguiente del monitor |

### Sistema

| Tecla | Acción |
|---|---|
| `Super + Shift + L` | Bloquear pantalla (`hypr/scripts/lock.sh`, ver [Pantalla de bloqueo](LOCKSCREEN.md)) |
| `Super + Ctrl + Q` | Menú de salida (wlogout) |
| `Super + Ctrl + R` | Recargar Hyprland |
| `Super + Shift + A` | Activar/desactivar animaciones |
| `Print` / `Super + Print` | Captura completa / de región (en `~/Pictures/Screenshots/`, que el atajo crea si falta) |
| `Super + Shift + rueda` / `Super + Shift + Z` | Zoom / restablecer zoom |
| Teclas multimedia | Volumen, brillo y reproducción (Spotify tiene prioridad) |
| `Caps Lock` mantenido + `h/j/k/l` | Scroll (Kanata) |

## Reposo y bloqueo

Hypridle (`hypridle.conf`) bloquea la sesión a los 15 minutos sin uso (`loginctl lock-session`, que llega a `scripts/lock.sh`), apaga las pantallas a los 30 (`scripts/dpms.sh off`; al volver las enciende) y **no suspende**: aquí `systemctl suspend` cuelga en s2idle (el bloque `listener` del final, comentado, es para volver a activarlo en otra máquina). Hypridle no recarga solo su config: `pkill -x hypridle; hyprctl dispatch 'hl.dsp.exec_cmd("hypridle")'`. El bloqueo en sí: [LOCKSCREEN.md](LOCKSCREEN.md).

## Monitores y workspaces

Cada máquina define sus monitores y qué monitor cumple cada rol en `hosts/<hostname>.lua`; cómo configurarlos y cómo agregar una máquina nueva: [paso 24 de la instalación](../dotfiles/INSTALL.md#24-configurar-monitores) y [Varias máquinas](../dotfiles/MACHINES.md#varias-máquinas). `Super + 1–0` va al workspace N del monitor activo (`lib/workspaces.lua`).
