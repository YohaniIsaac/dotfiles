#!/usr/bin/env bash
# harness-up.sh — Levanta el compositor ANIDADO donde se prueba hyprlock (y la configuración Lua) sin tocar la
# sesión real. Ver README.md de esta carpeta. Estado en $LOCK_HARNESS_DIR (por defecto $XDG_RUNTIME_DIR/lock-harness).
#
# Qué hace:
#   1. compila dump.so (volcado de fotogramas + PAM falso) en el directorio de estado;
#   2. lanza un Hyprland (config Lua: 0.55 o más) como ventana de TU sesión, en un workspace especial oculto
#      (sin DRM no arranca solo: necesita ser cliente de tu compositor);
#   3. le crea salidas virtuales 1920x1080 (headless) y desactiva la de la ventana, que oculta
#      no puede presentar fotogramas y retrasaba el bloqueo ~2 s.
#
# Variables (todas opcionales):
#   HARNESS_CONFIG   archivo Lua del compositor anidado. Por defecto, uno mínimo que carga config/input.lua de la
#                    configuración real: el anidado arranca con los valores por defecto de Hyprland y varios
#                    cambian cómo se reparte el foco (input.mouse_refocus = false…).
#   HARNESS_ENV      variables de entorno extra para el compositor anidado ("HYPR_HOST=nested PATH=/stubs:$PATH").
#   HARNESS_OUTPUTS  cuántas salidas virtuales crear (1 por defecto); cada una queda a la derecha de la anterior.
set -u
SRC="$(dirname "$(readlink -f "$0")")"
W="${LOCK_HARNESS_DIR:-${XDG_RUNTIME_DIR:?}/lock-harness}"
mkdir -p "$W"
[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || { echo "hay que correrlo dentro de una sesión de Hyprland"; exit 1; }

if [ -s "$W/wl" ] && [ -S "$XDG_RUNTIME_DIR/$(cat "$W/wl")" ]; then echo "ya está levantado ($(cat "$W/wl"))"; exit 0; fi

gcc -O2 -fPIC -shared -o "$W/dump.so" "$SRC/dump.c" -lEGL -lGLESv2 -ldl || exit 1

# Cada función de PAM que importe hyprlock debe estar sustituida por dump.so. Si no, llamaría al libpam REAL con un
# manejador falso (hyprlock 0.9.8 empezó a usar pam_set_item y se cayó con SIGSEGV) o, peor, hablaría con el PAM de
# verdad. Cuando falte alguna: agregarla a dump.c.
missing=$(comm -23 \
    <(nm -D "$(command -v hyprlock)" | awk '$1 == "U" && $2 ~ /^pam_/ { sub(/@.*/, "", $2); print $2 }' | sort -u) \
    <(nm -D "$W/dump.so" | awk '$2 == "T" && $3 ~ /^pam_/ { print $3 }' | sort -u))
[ -z "$missing" ] || { echo "ABORTO: hyprlock usa funciones de PAM que dump.so no sustituye: $(echo $missing)" >&2; exit 1; }

conf="${HARNESS_CONFIG:-$W/hyprland.lua}"
if [ -z "${HARNESS_CONFIG:-}" ]; then
  cat > "$conf" <<'EOF'
-- Config mínima del Hyprland anidado de pruebas (la escribe harness-up.sh).
hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        allow_session_lock_restore = true,
    },
})

-- La salida de la ventana oculta no puede presentar fotogramas: se desactiva aquí y no solo con el `eval` de
-- más abajo, que se pierde en cada recarga.
hl.monitor({ output = "WAYLAND-1", disabled = true })

-- Entrada, foco y animaciones como en la sesión real: con los valores por defecto, un clic en cualquier
-- ventana cerraba un popup por pérdida de foco y el usuario real no lo veía (falso positivo del 2026-10-20), y
-- las animaciones de capa por defecto dan diferencias que no existen en la sesión real.
local config_dir = os.getenv("HOME") .. "/.config/hypr/"
package.path = config_dir .. "?.lua;" .. config_dir .. "?/init.lua;" .. package.path
pcall(require, "config.input")
pcall(require, "config.animations")
EOF
fi
[ -f "$conf" ] || { echo "no existe la config $conf"; exit 1; }
conf=$(readlink -f "$conf")

# Lanza un comando en la sesión REAL dentro de un workspace especial oculto y sin robar el foco.
# Hyprland 0.57 (gestor Lua): `dispatch` recibe una expresión Lua. La 0.56 con hyprlang: despachador clásico `exec`.
# Se prueba primero la Lua: en la clásica da "Invalid dispatcher" sin efecto alguno.
live_exec() {   # $1 = regla de workspace, $2 = comando
  local out
  out=$(hyprctl dispatch "hl.dsp.exec_cmd([==[$2]==], { workspace = [==[$1]==] })" 2>&1)
  [ "$out" = ok ] || hyprctl dispatch exec "[workspace $1] $2" >/dev/null
}

before_hypr=$(ls "$XDG_RUNTIME_DIR/hypr" | sort)
before_wl=$(ls "$XDG_RUNTIME_DIR" | grep -E '^wayland-[0-9]+$' | sort)
live_exec "special:lockharness silent" "env HYPRLAND_NO_CRASHREPORTER=1 ${HARNESS_ENV:-} Hyprland --config $conf >$W/hyprland.out 2>&1"
for _ in $(seq 60); do
  wl=$(comm -13 <(echo "$before_wl") <(ls "$XDG_RUNTIME_DIR" | grep -E '^wayland-[0-9]+$' | sort) | head -1)
  [ -n "$wl" ] && break; sleep 0.25
done
sig=$(comm -13 <(echo "$before_hypr") <(ls "$XDG_RUNTIME_DIR/hypr" | sort) | head -1)
{ [ -n "${wl:-}" ] && [ -n "${sig:-}" ]; } || { echo "el compositor anidado no arrancó; mira $W/hyprland.out"; exit 1; }
[ "$sig" != "$HYPRLAND_INSTANCE_SIGNATURE" ] || { echo "ABORTO: la firma nueva es la de la sesión real"; exit 1; }
echo "$wl" > "$W/wl"; echo "$sig" > "$W/sig"; echo "$conf" > "$W/config"
# El patrón va anclado al inicio de la línea de comandos: sin el `^` también coincide el `sh -c` que lo lanza
# (hijo de tu compositor), y el «matar por PID» de harness-down.sh mataría ese envoltorio y no el Hyprland anidado.
pgrep -f "^Hyprland --config $conf" | head -1 > "$W/pid"
sleep 1

hc() { hyprctl --instance "$sig" "$@"; }
for _ in $(seq "${HARNESS_OUTPUTS:-1}"); do hc output create headless >/dev/null; sleep 0.4; done
mapfile -t outs < <(hc monitors -j | jq -r '.[] | select(.name | startswith("HEADLESS")) | .name' | sort)
hc eval 'hl.monitor({ output = "WAYLAND-1", disabled = true })' >/dev/null
x=0
for o in "${outs[@]}"; do
  hc eval "hl.monitor({ output = \"$o\", mode = \"1920x1080@60\", position = \"${x}x0\", scale = 1 })" >/dev/null
  x=$((x + 1920))
done
echo "${outs[0]}" > "$W/out"; printf '%s\n' "${outs[@]}" > "$W/outs"
echo "listo: display=$wl instancia=${sig:0:20}… salidas=${outs[*]}  config=$conf  estado en $W"
