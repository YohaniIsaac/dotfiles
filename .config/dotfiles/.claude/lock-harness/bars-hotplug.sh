#!/usr/bin/env bash
# bars-hotplug.sh [directorio-de-ags] — Prueba que la barra de AGS sigue a los monitores: una barra por pantalla al
# arrancar, y una sola por pantalla después de quitar y poner salidas (hotplug), con parpadeos, sin filtrar nada.
#
# Corre una instancia de PRUEBA de la barra (otro nombre en D-Bus, AGS_INSTANCE) dentro del compositor ANIDADO del
# arnés, con salidas virtuales que se quitan y se ponen. La barra real y las pantallas reales no se tocan: todo
# `hyprctl` va con --instance a la firma del anidado, y el script se niega si esa firma es la de la sesión real.
# (El 2026-09-27 un hotplug de prueba contra la sesión real agotó los descriptores de D-Bus y cerró todas las apps.)
#
# Qué comprueba: barras por salida al arrancar · quitar y crear salidas (8 ciclos) · parpadeo (quitar y crear en
# 0,2 s) · quitar la primera salida · `ags request bars` · popups tras los ciclos · modo inmersivo y su reconstrucción ·
# que los descriptores de archivo y los hilos del proceso no crezcan · que el log no avise de "out of tracking context".
#
# Sin argumentos prueba ~/.config/ags. Para probar otra copia (un clon): bars-hotplug.sh <clon>/.config/ags. Si el
# arnés no está levantado, lo levanta con dos salidas y lo cierra al terminar.
set -u
SRC="$(dirname "$(readlink -f "$0")")"
W="${LOCK_HARNESS_DIR:-${XDG_RUNTIME_DIR:?}/lock-harness}"
AGS_DIR="$(readlink -f "${1:-$HOME/.config/ags}")"
NAME="bars-hotplug-$$"
TMP="$(mktemp -d)"
pass=0; fail=0; started=0; APID=""

# `ags run` escribe su bundle en $XDG_RUNTIME_DIR/ags.js, el MISMO archivo que lee `gjs -m` en la barra REAL: la de
# prueba lo pisa. A la real no le afecta (ya lo tiene cargado), pero si la barra real se reinicia sola lo vuelve a
# generar; aun así un script de pruebas no debe dejar tocado un archivo de la sesión real. Se respalda y se restaura.
AGSJS="${XDG_RUNTIME_DIR:?}/ags.js"
[ -e "$AGSJS" ] && cp -p "$AGSJS" "$TMP/ags.js.bak"

expect() { # descripción, esperado, obtenido
    if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "  ok    $1"; else fail=$((fail + 1)); echo "  FALLO $1 — esperaba [$2], obtuve [$3]"; fi
}
section() { echo "== $* =="; }

cleanup() {
    if [ -n "$APID" ]; then
        # por PID (nunca por nombre): primero el gjs hijo, luego `ags run`
        for c in $(pgrep -P "$APID"); do kill "$c" 2>/dev/null; done
        kill "$APID" 2>/dev/null
    fi
    if [ "$started" = 1 ]; then "$SRC/harness-down.sh" >/dev/null 2>&1; fi
    [ -e "$TMP/ags.js.bak" ] && cp -p "$TMP/ags.js.bak" "$AGSJS"
    rm -rf "$TMP"
}
trap cleanup EXIT

if ! { [ -s "$W/wl" ] && [ -S "$XDG_RUNTIME_DIR/$(cat "$W/wl")" ]; }; then
    HARNESS_OUTPUTS=2 "$SRC/harness-up.sh" >/dev/null || { echo "no se pudo levantar el arnés"; exit 1; }
    started=1
fi
SIG=$(cat "$W/sig"); WL=$(cat "$W/wl")
[ -n "$SIG" ] && [ "$SIG" != "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || { echo "ABORTO: la firma del anidado coincide con la de la sesión real"; exit 1; }
hc() { hyprctl --instance "$SIG" "$@"; }
command -v jq >/dev/null || { echo "falta jq"; exit 1; }

# La barra no compila sin ags/colors.scss, que genera Matugen y no va al repo: en un clon se usa el de por defecto.
if [ ! -e "$AGS_DIR/colors.scss" ]; then
    cp -a "$AGS_DIR" "$TMP/ags" && cp "$AGS_DIR/../matugen/defaults/ags-colors.scss" "$TMP/ags/colors.scss" && AGS_DIR="$TMP/ags"
    echo "(sin colors.scss: se prueba una copia con los colores por defecto de matugen/defaults)"
fi

bars()  { hc layers -j | jq -c '[to_entries[] | {(.key): ([.value.levels[][] | select(.namespace == "gtk4-layer-shell")] | length)}] | add'; }
want()  { hc monitors -j | jq -c '[.[] | {(.name): 1}] | add'; }
fds()   { ls "/proc/$GJS/fd" 2>/dev/null | wc -l; }
threads() { ls "/proc/$GJS/task" 2>/dev/null | wc -l; }
eventually() { # descripción, comando que imprime lo que hay; espera hasta 10 s a que sea igual a $(want)
    local i got expected
    for i in $(seq 40); do got=$("$2"); expected=$(want); [ "$got" = "$expected" ] && break; sleep 0.25; done
    expect "$1" "$expected" "$got"
}
last_output()  { hc monitors -j | jq -r '.[-1].name'; }
first_output() { hc monitors -j | jq -r '.[0].name'; }
ensure_two() { while [ "$(hc monitors -j | jq length)" -lt 2 ]; do hc output create headless >/dev/null; sleep 0.5; done; }

ensure_two
section "arranque de la barra de prueba ($AGS_DIR)"
env WAYLAND_DISPLAY="$WL" HYPRLAND_INSTANCE_SIGNATURE="$SIG" GSK_RENDERER=cairo AGS_INSTANCE="$NAME" \
    ags run "$AGS_DIR" --log-file "$TMP/ags.log" > "$TMP/ags.out" 2>&1 < /dev/null &
APID=$!
GJS=""
for _ in $(seq 60); do GJS=$(pgrep -P "$APID" | head -1); [ -n "$GJS" ] && [ "$(bars)" = "$(want)" ] && break; sleep 0.25; done
[ -n "$GJS" ] || { echo "la barra de prueba no arrancó:"; cat "$TMP/ags.out" | head; exit 1; }
sleep 2   # que termine de asentarse (la red de seguridad del arranque revisa a los 2,5 y 6 s)
eventually "una barra por salida" bars

section "quitar y poner salidas"
for i in 1 2 3 4 5 6 7 8; do
    hc output remove "$(last_output)" >/dev/null; sleep 0.5
    expect "ciclo $i: al quitar, la barra del monitor que se fue desaparece enseguida (sin quedar apilada en otro)" "$(want)" "$(bars)"
    hc output create headless >/dev/null
    eventually "ciclo $i: al poner otra, aparece su barra (~1 s)" bars
    # La referencia de descriptores e hilos se toma tras dos ciclos: los hilos auxiliares de GLib/Gio nacen con el uso.
    [ "$i" = 2 ] && { FDS0=$(fds); TH0=$(threads); }
done

section "parpadeo: quitar y poner en 0,2 s"
for i in 1 2; do
    hc output remove "$(last_output)" >/dev/null; sleep 0.2; hc output create headless >/dev/null
    eventually "parpadeo $i: una barra por salida" bars
done

section "quitar la primera salida"
hc output remove "$(first_output)" >/dev/null
eventually "una barra por salida" bars
ensure_two; eventually "con una salida más" bars

section "ags request bars"
got=$(ags request -i "$NAME" bars | sed 's/^barras: //' | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')
expect "responde con las salidas" "$(hc monitors -j | jq -r '[.[].name] | sort | join(" ")')" "$got"
eventually "una barra por salida tras rehacerlas" bars

section "popups tras los ciclos"
out=$(last_output)
expect "abre el popup de audio en $out" "ok" "$(ags request -i "$NAME" popup audio-popup "$out")"; sleep 1
expect "se ve el fondo de popups de $out" "1" "$(hc layers -j | jq --arg o "$out" '[.[$o].levels[][] | select(.namespace == "ags-popup-backdrop")] | length')"
expect "lo cierra" "ok" "$(ags request -i "$NAME" popup audio-popup "$out")"; sleep 1
expect "una salida inexistente da un aviso, no un error" "audio-popup no tiene píldora de origen en HEADLESS-99" "$(ags request -i "$NAME" popup audio-popup HEADLESS-99)"

section "modo inmersivo"
read -r -a ids <<< "$(hc monitors -j | jq -r '[.[].activeWorkspace.id] | join(" ")')"
ags request -i "$NAME" immersive "${ids[@]}" >/dev/null; sleep 1
expect "oculta la barra de cada monitor con su workspace en la lista" "0" "$(bars | jq '[.[]] | add')"
ags request -i "$NAME" bars >/dev/null; sleep 2.5
expect "al rehacer las barras siguen ocultas" "0" "$(bars | jq '[.[]] | add')"
ags request -i "$NAME" immersive >/dev/null; sleep 1
eventually "al salir vuelven todas" bars

section "sin fugas (descriptores, hilos, avisos)"
sleep 2
expect "descriptores de archivo del proceso (inicio $FDS0)" "ok" "$([ "$(fds)" -le $((FDS0 + 2)) ] && echo ok || echo "$(fds)")"
expect "hilos del proceso (tras dos ciclos: $TH0; los auxiliares de GLib se estabilizan en +3)" "ok" "$([ "$(threads)" -le $((TH0 + 4)) ] && echo ok || echo "$(threads)")"
expect "el log no avisa de ámbitos perdidos (out of tracking context)" "0" "$(grep -c 'out of tracking context' "$TMP/ags.log" "$TMP/ags.out" 2>/dev/null | awk -F: '{s += $2} END {print s + 0}')"

echo
echo "$pass correctas, $fail fallos"
[ "$fail" = 0 ]
