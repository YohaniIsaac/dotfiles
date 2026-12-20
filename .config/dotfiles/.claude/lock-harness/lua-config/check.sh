#!/usr/bin/env bash
# check.sh [static|nested|parity|all] — Comprueba la configuración Lua de Hyprland (~/.config/hypr). Sale con código 1 si algo falla.
#
#   static   Sin compositor: sintaxis (Lua 5.5), `Hyprland --verify-config` aislado con cada perfil de hosts/, la config
#            ejecutada con un `hl` simulado y los globales prohibidos (mock_dump.lua), las pruebas de la lógica de lib/
#            (logic_test.lua) y lua-language-server contra los stubs de Hyprland.
#   nested   Contra un Hyprland anidado REAL (el instalado): lo levanta con esta config, abre ventanas de prueba propias
#            (kitty con --config NONE y clase check-*, cerradas por PID), comprueba atajos, workspaces por monitor, foco, modo
#            inmersivo, popup de yazi, reglas, zoom y recarga, y lo cierra. Tarda ~1 min. Se niega si ya hay un anidado
#            levantado (lo usará otra prueba): ciérralo antes con harness-down.sh.
#   parity   Solo mientras existan los .conf de Hyprland ≤ 0.56 y la sesión viva sea esa: levanta el anidado con el Lua y
#            compara su efecto con el del compositor vivo (parity.py: opciones, atajos, workspaces, animaciones, env, exec
#            y perfiles). No forma parte de `all`. Se borra con los .conf.
#   all      static y nested (por defecto).
#
# Cuándo correrlo: tras editar ~/.config/hypr/**.lua y tras cada actualización de Hyprland. `--verify-config` EJECUTA el Lua
# de carga (un hl.exec_cmd a nivel superior se lanzaría de verdad): por eso corre con un HOME y un XDG_* de prueba.
set -u
HERE="$(dirname "$(readlink -f "$0")")"
HARNESS="$(dirname "$HERE")"
CFG="${HYPR_CONFIG_DIR:-$HOME/.config/hypr}"
MODE="${1:-all}"
TMP="$(mktemp -d)"
mkdir -p "$TMP/home" "$TMP/xdg" "$TMP/run"; chmod 700 "$TMP/run"
pass=0; fail=0
PIDS="$TMP/pids"; : > "$PIDS"
started=0

expect() { # descripción, esperado, obtenido
    if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "  FALLO: $1 — esperaba [$2], obtuve [$3]"; fi
}
section() { echo "== $* =="; }

cleanup() {
    while read -r pid; do [ -n "$pid" ] && kill "$pid" 2>/dev/null; done < "$PIDS"
    if [ "$started" = 1 ]; then "$HARNESS/harness-down.sh" >/dev/null 2>&1; fi
    rm -rf "$TMP"
}
trap cleanup EXIT

profiles() { ls "$CFG"/hosts/*.lua | xargs -n1 basename | sed 's/\.lua$//'; }

# ---------------------------------------------------------------------------------------------------------------- static
static() {
    section "sintaxis (Lua 5.5)"
    local bad=0 f
    while IFS= read -r f; do lua5.5 -e "assert(loadfile('$f'))" 2>&1 || bad=$((bad + 1)); done \
        < <(find "$CFG" -name '*.lua' -not -path '*/node_modules/*')
    expect "archivos .lua sin errores de sintaxis" 0 "$bad"

    section "Hyprland --verify-config (aislado) con cada perfil"
    local p out
    for p in "" $(profiles); do
        out=$(timeout 30 env -i HOME="$TMP/home" PATH=/usr/bin XDG_CONFIG_HOME="$TMP/xdg" XDG_RUNTIME_DIR="$TMP/run" \
              HYPR_IMMERSIVE_STATE="$TMP/imm" ${p:+HYPR_HOST=$p} Hyprland --verify-config -c "$CFG/hyprland.lua" 2>&1 \
              | sed 's/\x1b\[[0-9;]*m//g' | grep -v -E 'DEBUG|Socket 2|^$|Config parsing result')
        expect "perfil ${p:-<hostname real>}" "config ok" "$out"
    done

    section "config con hl simulado y globales prohibidos"
    local dump
    dump=$(HYPR_IMMERSIVE_STATE="$TMP/imm" lua5.5 "$HERE/mock_dump.lua" "$CFG" 2>&1)
    if echo "$dump" | head -c1 | grep -q '{'; then
        echo "$dump" > "$TMP/dump.json"
        expect "todos los atajos llevan descripción" 0 "$(jq '[.binds[] | select(.opts.description == null)] | length' "$TMP/dump.json")"
        echo "  atajos: $(jq '.binds | length' "$TMP/dump.json") · reglas de workspace: $(jq '.ws_rules | length' "$TMP/dump.json")"
    else
        expect "la config se ejecuta con el hl simulado" "JSON" "$(echo "$dump" | head -3 | tr '\n' ' ')"
    fi

    section "selección del perfil de la máquina (lib/host.lua en un árbol de prueba)"
    local T="$TMP/hosttree" hn
    mkdir -p "$T/lib" "$T/hosts"
    cp "$CFG/lib/host.lua" "$T/lib/host.lua"
    printf 'return { monitors = {}, roles = { "A" } }\n' > "$T/hosts/alpha.lua"
    printf 'return { monitors = {}, roles = { "B" } }\n' > "$T/hosts/beta.lua"
    printf 'return { monitors = {}, roles = { "D" } }\n' > "$T/hosts/default.lua"
    printf 'error("boom")\n' > "$T/hosts/broken.lua"
    hn=$(head -n1 /etc/hostname 2>/dev/null | tr -d ' \t' | cut -d. -f1); hn="${hn:-default}"
    role_of() { case "$1" in alpha) echo A;; beta) echo B;; *) echo D;; esac; }   # el rol que daría el árbol de prueba a ese nombre
    hostcase() { # descripción, esperado "nombre rol avisos", contenido del archivo `host` ("" = sin archivo), $HYPR_HOST ("" = sin definir)
        rm -f "$T/host"; [ -n "$3" ] && printf '%b' "$3" > "$T/host"
        local got
        got=$(env -i PATH=/usr/bin ${4:+HYPR_HOST=$4} lua5.5 - "$T" <<'LUA'
package.path = arg[1] .. "/?.lua;" .. package.path
local notes = 0
hl = { notification = { create = function() notes = notes + 1 end } }
local h = require("lib.host")
print(h.name() .. " " .. h.profile().roles[1] .. " " .. notes)
LUA
)
        expect "$1" "$2" "$got"
    }
    hostcase "\$HYPR_HOST gana al archivo host" "alpha A 0" "beta\n" alpha
    hostcase "el archivo host gana al hostname" "beta B 0" "beta\n" ""
    hostcase "el archivo host admite espacios y un nombre con dominio" "beta B 0" "  beta.local \n" ""
    hostcase "sin archivo ni variable: el hostname de la máquina (o default)" "$hn $(role_of "$hn") 0" "" ""
    hostcase "un archivo host vacío no cuenta" "$hn $(role_of "$hn") 0" "\n" ""
    hostcase "un perfil que no existe cae en default sin avisar" "ghost D 0" "beta\n" ghost
    hostcase "un perfil roto cae en default y avisa una vez" "broken D 1" "" broken

    section "paleta de colores (lib/palette.lua en un árbol de prueba)"
    # colors.lua lo genera Matugen y no va al repo: en un clon recién bajado no existe, y la config debe cargar igual.
    local P="$TMP/palettetree"
    mkdir -p "$P/hypr/lib" "$P/matugen/defaults"
    cp "$CFG/lib/palette.lua" "$P/hypr/lib/palette.lua"
    printf 'return { primary = "default" }\n' > "$P/matugen/defaults/hypr-colors.lua"
    palettecase() { # descripción, esperado "color avisos", contenido de colors.lua ("" = sin archivo)
        rm -f "$P/hypr/colors.lua"; [ -n "$3" ] && printf '%b' "$3" > "$P/hypr/colors.lua"
        local got
        got=$(env -i PATH=/usr/bin lua5.5 - "$P/hypr" <<'LUA'
package.path = arg[1] .. "/?.lua;" .. package.path
local notes = 0
hl = { notification = { create = function() notes = notes + 1 end } }
print(require("lib.palette").primary .. " " .. notes)
LUA
)
        expect "$1" "$2" "$got"
    }
    palettecase "sin colors.lua: la paleta por defecto, sin avisar" "default 0" ""
    palettecase "con colors.lua: la de la máquina" "machine 0" 'return { primary = "machine" }\n'
    palettecase "un colors.lua roto: la de por defecto y avisa una vez" "default 1" 'return {{{\n'

    section "lógica de lib/ (hl simulado con estado)"
    for p in "" yt-home default; do
        out=$(env HYPR_IMMERSIVE_STATE="$TMP/imm" ${p:+HYPR_HOST=$p} lua5.5 "$HERE/logic_test.lua" "$CFG" 2>&1)
        expect "perfil ${p:-<hostname real>}: 0 fallos" "0" "$(echo "$out" | tail -1 | sed -E 's/.*correctas, ([0-9]+) fallos.*/\1/')"
        echo "$out" | grep '^FALLO' | sed 's/^/  /'
    done

    section "lua-language-server contra los stubs"
    local ls; ls=$(command -v lua-language-server || echo "$HOME/.local/share/nvim/mason/bin/lua-language-server")
    if [ -x "$ls" ]; then
        mkdir -p "$TMP/luals"
        out=$(timeout 180 "$ls" --check "$CFG" --configpath "$CFG/.luarc.json" --logpath "$TMP/luals" --metapath "$TMP/luals" \
              --checklevel=Hint 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | tail -1 | sed 's/.*Diagnosis/Diagnosis/')
        expect "diagnóstico de tipos" "Diagnosis completed, no problems found" "$out"
    else
        echo "  (sin lua-language-server: se omite)"
    fi
}

# ---------------------------------------------------------------------------------------------------------------- nested
nested() {
    local W="${LOCK_HARNESS_DIR:-${XDG_RUNTIME_DIR:?}/lock-harness}"
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || { echo "hay que correrlo dentro de una sesión de Hyprland"; fail=$((fail + 1)); return; }
    if [ -s "$W/sig" ] && [ -S "$XDG_RUNTIME_DIR/$(cat "$W/wl" 2>/dev/null)" ]; then
        echo "ya hay un anidado levantado: ciérralo con $HARNESS/harness-down.sh y repite"; fail=$((fail + 1)); return
    fi
    case "$PATH" in *" "*) echo "PATH con espacios: no se puede pasar al anidado"; fail=$((fail + 1)); return;; esac
    : > "$TMP/notify.log"; : > "$TMP/ags.log"
    (cd "$HARNESS" && HARNESS_CONFIG="$HERE/hyprland.lua" HARNESS_OUTPUTS=3 \
        HARNESS_ENV="HYPR_HOST=nested HYPR_IMMERSIVE_STATE=$TMP/imm PATH=$HARNESS/stub:$PATH FAKE_NOTIFY_LOG=$TMP/notify.log FAKE_AGS_LOG=$TMP/ags.log" \
        ./harness-up.sh >/dev/null 2>&1) || { echo "no se pudo levantar el anidado"; fail=$((fail + 1)); return; }
    started=1
    local SIG WL; SIG=$(cat "$W/sig"); WL=$(cat "$W/wl")
    [ "$SIG" != "$HYPRLAND_INSTANCE_SIGNATURE" ] && [ "$WL" != "$WAYLAND_DISPLAY" ] || { echo "ABORTO: el anidado es la sesión real"; fail=$((fail + 1)); return; }
    hc() { hyprctl --instance "$SIG" "$@"; }
    ev() { hc eval "$1" 2>&1 | head -1; }
    mon_ws() { hc monitors -j | jq -r --arg m "$1" '.[] | select(.name == $m) | .activeWorkspace.id'; }
    focused() { hc monitors -j | jq -r '.[] | select(.focused) | .name'; }
    active_class() { hc activewindow -j | jq -r '.class // "ninguna"'; }
    spawn() {
        env WAYLAND_DISPLAY="$WL" setsid kitty --config NONE -o confirm_os_window_close=0 --class "$1" -e sleep 900 >/dev/null 2>&1 &
        echo $! >> "$PIDS"
        local i; for i in $(seq 40); do hc clients -j | jq -e --arg c "$1" 'any(.[]; .class == $c)' >/dev/null && { sleep 0.3; return 0; }; sleep 0.25; done
        echo "  no apareció la ventana $1"; return 1
    }
    cprop() { hc clients -j | jq -r --arg c "$1" ".[] | select(.class == \$c) | $2"; }
    mx() { hc monitors -j | jq -r --arg m "$1" '.[] | select(.name == $m) | .x'; }
    box() { hc clients -j | jq -c --argjson ws "$1" '[.[] | select(.workspace.id == $ws and (.class | startswith("check-")))] | [(map(.at[0]) | min), (map(.at[1]) | min), (map(.at[0] + .size[0]) | max), (map(.at[1] + .size[1]) | max)]'; }
    local W1=HEADLESS-1 W2=HEADLESS-2 W3=HEADLESS-3

    section "carga: errores, atajos y reglas de workspace en el compositor real"
    expect "sin errores de configuración" "" "$(hc configerrors | tr -d '\n ')"
    expect "tres salidas, cada una en el primer workspace de su bloque" "1 11 21" "$(echo "$(mon_ws $W1) $(mon_ws $W2) $(mon_ws $W3)")"
    expect "30 reglas de workspace" 30 "$(hc workspacerules -j | jq length)"
    expect "las reglas llevan monitor y default" "HEADLESS-1 HEADLESS-2 HEADLESS-3" "$(hc workspacerules -j | jq -r '[.[] | select(.default == true) | .monitor] | join(" ")')"
    hc binds -j > "$TMP/nested_binds.json"
    lua5.5 "$HERE/mock_dump.lua" "$CFG" > "$TMP/mock.json" 2>&1
    expect "los atajos registrados son los de la simulación (teclas y banderas)" "iguales" "$(python3 -I - "$TMP/nested_binds.json" "$TMP/mock.json" <<'PY'
import json, sys
M = {"SHIFT": 1, "CTRL": 4, "CONTROL": 4, "ALT": 8, "SUPER": 64}
def lua_t(b):
    parts = [p.strip() for p in b["keys"].split("+")]
    mask = 0
    for p in parts[:-1]: mask |= M[p.upper()]
    o = b["opts"]
    return (mask, parts[-1].lower(), bool(o.get("locked")), bool(o.get("repeating")), bool(o.get("mouse")), bool(o.get("release")))
def real_t(b): return (b["modmask"], b["key"].lower(), b["locked"], b["repeat"], b["mouse"], b["release"])
real = {real_t(b) for b in json.load(open(sys.argv[1]))}
mock = {lua_t(b) for b in json.load(open(sys.argv[2]))["binds"]}
print("iguales" if real == mock else "solo real: %s · solo simulación: %s" % (sorted(real - mock)[:3], sorted(mock - real)[:3]))
PY
)"

    section "workspaces por monitor"
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-1" }))' >/dev/null
    expect "focus(3) en el monitor 1" ok "$(ev 'require("lib.workspaces").focus(3)()')"; expect "  → workspace 3" 3 "$(mon_ws $W1)"
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-2" }))' >/dev/null; ev 'require("lib.workspaces").focus(3)()' >/dev/null
    expect "focus(3) en el monitor 2 va al 13" 13 "$(mon_ws $W2)"
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-3" }))' >/dev/null; ev 'require("lib.workspaces").focus(10)()' >/dev/null
    expect "focus(10) en el monitor 3 va al 30" 30 "$(mon_ws $W3)"
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-1" }))' >/dev/null; ev 'hl.dispatch(hl.dsp.focus({ workspace = 1 }))' >/dev/null
    ev 'require("lib.workspaces").cycle(-1)()' >/dev/null; expect "cycle(-1) del primero salta al último del bloque" 10 "$(mon_ws $W1)"
    ev 'require("lib.workspaces").cycle(1)()' >/dev/null; expect "cycle(+1) del último vuelve al primero" 1 "$(mon_ws $W1)"
    ev 'require("lib.workspaces").toggle_main_monitors()()' >/dev/null; expect "alternar monitores principales: 1 → 2" "$W2" "$(focused)"
    ev 'require("lib.workspaces").toggle_main_monitors()()' >/dev/null; expect "alternar monitores principales: 2 → 1" "$W1" "$(focused)"
    expect "ir a un workspace nuevo no da avisos" ok "$(ev 'require("lib.workspaces").focus(6)()')"

    section "ventanas: mover entre workspaces y monitores; foco sin saltar de monitor"
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-1" }))' >/dev/null; ev 'hl.dispatch(hl.dsp.focus({ workspace = 1 }))' >/dev/null; spawn check-a
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-2" }))' >/dev/null; ev 'hl.dispatch(hl.dsp.focus({ workspace = 11 }))' >/dev/null; spawn check-b
    ev 'hl.dispatch(hl.dsp.focus({ window = "class:check-a" }))' >/dev/null
    ev 'require("lib.windows").focus_within_monitor("right")()' >/dev/null
    expect "foco a la derecha NO cruza hacia el otro monitor" check-a "$(active_class)"
    ev 'hl.dispatch(hl.dsp.focus({ direction = "right" }))' >/dev/null
    expect "  (contrafáctico: el despachador a pelo sí cruza)" check-b "$(active_class)"
    ev 'hl.dispatch(hl.dsp.focus({ window = "class:check-a" }))' >/dev/null
    ev 'require("lib.workspaces").move_window(5)()' >/dev/null
    expect "move_window(5) lleva la ventana al workspace 5" 5 "$(cprop check-a '.workspace.id')"
    ev 'require("lib.workspaces").send_window_to_monitor(2)()' >/dev/null
    expect "send_window_to_monitor(2) la manda al monitor 2" 2 "$(cprop check-a '.monitor')"

    section "todo flotante"
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-2" }))' >/dev/null
    ev 'require("lib.windows").toggle_float_all()' >/dev/null
    expect "activar: las ventanas del workspace flotan" "true" "$(cprop check-b '.floating')"
    spawn check-c; expect "una ventana nueva del workspace flota sola" "true" "$(cprop check-c '.floating')"
    ev 'require("lib.windows").toggle_float_all()' >/dev/null
    expect "desactivar: vuelven al mosaico" "false" "$(cprop check-b '.floating')"

    section "modo inmersivo en el workspace de HEADLESS-2"
    local ws2; ws2=$(cprop check-b '.workspace.id'); local x0; x0=$(mx $W2)
    local base; base=$(box "$ws2")
    ev "require(\"lib.immersive\").toggle($ws2)" >/dev/null; sleep 0.6
    expect "activado: las ventanas ocupan el monitor entero con borde de 1 px" "[$((x0 + 1)),1,$((x0 + 1919)),1079]" "$(box "$ws2")"
    expect "  la regla conserva el monitor y quita gaps, redondeo y sombra" "HEADLESS-2 [0,0,0,0] false false" "$(hc workspacerules -j | jq -r --arg w "$ws2" '.[] | select(.workspaceString == $w) | "\(.monitor) \(.gapsIn | tostring | gsub(" ";"")) \(.rounding) \(.shadow)"')"
    expect "  todas las ventanas llevan la etiqueta" "immersive immersive immersive" "$(hc clients -j | jq -r --argjson w "$ws2" '[.[] | select(.workspace.id == $w) | .tags[]?] | join(" ")')"
    ev 'hl.dispatch(hl.dsp.focus({ window = "class:check-b" }))' >/dev/null
    local ca cb; ca=$(hc clients -j | jq -r '.[] | select(.class == "check-b").address'); cb=$(hc clients -j | jq -r '.[] | select(.class == "check-c").address')
    # Los colores salen de la paleta que carga la config (colors.lua de la máquina o la de por defecto): cada máquina
    # tiene la suya, así que no se comparan con un valor fijo. `hyprctl getprop` los da como aarrggbb.
    palette_argb() { # clave de la paleta
        env -i PATH=/usr/bin lua5.5 - "$CFG" "$1" <<'LUA'
package.path = arg[1] .. "/?.lua;" .. package.path
hl = { notification = { create = function() end } }
print((require("lib.palette")[arg[2]]:gsub("^rgba%((%x%x)(%x%x)(%x%x)(%x%x)%)$", "%4%1%2%3")))
LUA
    }
    expect "  borde con foco = primary; sin foco = scrim" "$(palette_argb primary) $(palette_argb scrim)" "$(echo "$(hc getprop address:$ca active_border_color | cut -c1-8) $(hc getprop address:$cb active_border_color | cut -c1-8)")"
    expect "  avisó a la barra y a swaync" "request immersive $ws2|-t 1500 Modo inmersivo Activado (workspace $ws2)" "$(tail -1 "$TMP/ags.log")|$(tail -1 "$TMP/notify.log")"
    spawn check-d; expect "  una ventana nueva toma la etiqueta sola" immersive "$(cprop check-d '.tags[0]')"
    ev "hl.dispatch(hl.dsp.window.move({ window = \"class:check-d\", workspace = 14, follow = false }))" >/dev/null; sleep 0.4
    expect "  sacada a otro workspace pierde la etiqueta" "null" "$(cprop check-d '.tags[0] // "null"')"
    hc reload >/dev/null; sleep 2
    expect "  tras recargar, la regla se rehace sola" "[0,0,0,0]" "$(hc workspacerules -j | jq -r --arg w "$ws2" '.[] | select(.workspaceString == $w) | .gapsIn | tostring | gsub(" ";"")')"
    ev "require(\"lib.immersive\").toggle($ws2)" >/dev/null; sleep 0.6
    expect "desactivado: vuelve a la geometría de antes" "$base" "$(box "$ws2")"
    expect "  y la regla a los valores de la configuración" "[5,5,5,5] 2 true true" "$(hc workspacerules -j | jq -r --arg w "$ws2" '.[] | select(.workspaceString == $w) | "\(.gapsIn | tostring | gsub(" ";"")) \(.borderSize) \(.rounding) \(.shadow)"')"

    section "reglas de ventana y popup de yazi"
    ev 'hl.dispatch(hl.dsp.focus({ monitor = "HEADLESS-1" }))' >/dev/null
    spawn 'brave-__run_user_1000_image-open_x.html-Default'
    expect "image-open se maximiza (respeta gaps)" 1 "$(cprop 'brave-__run_user_1000_image-open_x.html-Default' '.fullscreen')"
    ev 'require("lib.windows").yazi_popup()' >/dev/null
    for _ in $(seq 40); do [ "$(hc clients -j | jq '[.[] | select(.class == "yazi-popup")] | length')" -ge 1 ] && break; sleep 0.25; done; sleep 0.6
    local m1w m1h; m1w=1920; m1h=1080
    expect "1.ª pulsación: popup flotante al 75 % × 80 %" "true [$((m1w * 75 / 100)),$((m1h * 80 / 100))]" "$(hc clients -j | jq -r '.[] | select(.class == "yazi-popup") | "\(.floating) \(.size | tostring | gsub(" ";""))"' | head -1)"
    ev 'require("lib.windows").yazi_popup()' >/dev/null; sleep 0.5
    expect "2.ª pulsación: lo conserva (mosaico y etiqueta yazi-kept)" "false yazi-kept" "$(hc clients -j | jq -r '.[] | select(.class == "yazi-popup") | "\(.floating) \(.tags[0])"' | head -1)"
    ev 'require("lib.windows").yazi_popup()' >/dev/null
    for _ in $(seq 40); do [ "$(hc clients -j | jq '[.[] | select(.class == "yazi-popup")] | length')" -ge 2 ] && break; sleep 0.25; done
    expect "3.ª pulsación: abre uno nuevo" 2 "$(hc clients -j | jq '[.[] | select(.class == "yazi-popup")] | length')"

    section "zoom y animaciones"
    ev 'require("lib.display").zoom_by(0.5)()' >/dev/null; expect "zoom +0.5" 1.5 "$(hc getoption cursor.zoom_factor -j | jq -r '.float' | sed -E 's/0+$//; s/\.$//')"
    ev 'require("lib.display").zoom_by(50)()' >/dev/null; expect "el zoom topa en 10" 10 "$(hc getoption cursor.zoom_factor -j | jq -r '.float' | sed -E 's/0+$//; s/\.$//')"
    ev 'require("lib.display").reset_zoom()' >/dev/null; expect "restablecer el zoom" 1 "$(hc getoption cursor.zoom_factor -j | jq -r '.float' | sed -E 's/0+$//; s/\.$//')"
    ev 'require("lib.display").toggle_animations()' >/dev/null; expect "alternar animaciones (apaga)" false "$(hc getoption animations.enabled -j | jq -r '.bool')"
    ev 'require("lib.display").toggle_animations()' >/dev/null; expect "alternar animaciones (enciende)" true "$(hc getoption animations.enabled -j | jq -r '.bool')"

    section "recarga"
    local before; before=$(hc binds -j | jq length); hc reload >/dev/null; sleep 2
    expect "tras recargar no se duplican los atajos" "$before" "$(hc binds -j | jq length)"
    expect "  ni hay errores de configuración" "" "$(hc configerrors | tr -d '\n ')"
    expect "  y las salidas siguen en su sitio (la de la ventana, desactivada)" "3" "$(hc monitors -j | jq length)"
}

# ---------------------------------------------------------------------------------------------------------------- parity
parity() {
    local W="${LOCK_HARNESS_DIR:-${XDG_RUNTIME_DIR:?}/lock-harness}"
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || { echo "hay que correrlo dentro de una sesión de Hyprland"; fail=$((fail + 1)); return; }
    if [ -s "$W/sig" ] && [ -S "$XDG_RUNTIME_DIR/$(cat "$W/wl" 2>/dev/null)" ]; then
        echo "ya hay un anidado levantado: ciérralo con $HARNESS/harness-down.sh y repite"; fail=$((fail + 1)); return
    fi
    case "$PATH" in *" "*) echo "PATH con espacios: no se puede pasar al anidado"; fail=$((fail + 1)); return;; esac
    : > "$TMP/notify.log"; : > "$TMP/ags.log"
    (cd "$HARNESS" && HARNESS_CONFIG="$HERE/hyprland.lua" HARNESS_OUTPUTS=3 \
        HARNESS_ENV="HYPR_HOST=nested HYPR_IMMERSIVE_STATE=$TMP/imm PATH=$HARNESS/stub:$PATH FAKE_NOTIFY_LOG=$TMP/notify.log FAKE_AGS_LOG=$TMP/ags.log" \
        ./harness-up.sh >/dev/null 2>&1) || { echo "no se pudo levantar el anidado"; fail=$((fail + 1)); return; }
    started=1
    local SIG; SIG=$(cat "$W/sig")
    [ "$SIG" != "$HYPRLAND_INSTANCE_SIGNATURE" ] || { echo "ABORTO: el anidado es la sesión real"; fail=$((fail + 1)); return; }
    section "paridad con la sesión viva (parity.py)"
    if python3 -I "$HERE/parity.py" "$SIG"; then pass=$((pass + 1)); else fail=$((fail + 1)); fi
}

case "$MODE" in
    static) static ;;
    nested) nested ;;
    parity) parity ;;
    all)    static; nested ;;
    *)      echo "uso: ${0##*/} [static|nested|parity|all]"; exit 2 ;;
esac
echo
echo "$pass correctas, $fail fallos"
[ "$fail" = 0 ]
