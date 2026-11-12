#!/usr/bin/env bash
# toggle-immersive.sh [workspace] — Modo inmersivo del workspace (por defecto el activo): sin gaps, sin
# borde, sin redondeo y sin barra, de modo que las ventanas en mosaico ocupan la pantalla entera. Siguen
# siendo mosaico normal: se pueden redimensionar (Super+Ctrl+hjkl, Super+clic derecho), mover y cerrar.
#
# Estado: ids de workspace en $XDG_RUNTIME_DIR/hypr-immersive. Los valores normales se leen de la config
# en vivo (getoption), así que no hay números repetidos aquí. La barra la oculta AGS (`ags request
# immersive <ids>`); si AGS no responde, el resto igual se aplica.
#
# Trampa medida en Hyprland 0.56: la regla de workspace `bordersize` no reacomoda las ventanas YA abiertas
# (reservan 2 px de borde hasta que ocurre un evento de ventana), y `setprop … unset` por sí solo no
# refresca. Lo que sí funciona: fijar el valor con `setprop border_size <n>` en cada ventana del workspace
# (al salir, fijarlo y soltarlo con `unset` para no dejarlas bloqueadas). Las ventanas que se abren después
# toman el valor de la regla de workspace.
set -u

state="${XDG_RUNTIME_DIR:-/tmp}/hypr-immersive"
touch "$state"

ws="${1:-$(hyprctl activeworkspace -j | jq -r .id)}"
[[ "$ws" =~ ^-?[0-9]+$ ]] || exit 1

opt() { hyprctl getoption "$1" -j | jq -r '.int // .custom // .float' | awk '{print $1}'; }
setprop_all() {   # $1 = valor de border_size para cada ventana del workspace
    local a
    for a in $(hyprctl clients -j | jq -r --argjson w "$ws" '.[]|select(.workspace.id==$w)|.address'); do
        hyprctl dispatch setprop "address:$a" border_size "$1" >/dev/null
    done
}

if grep -qx -- "$ws" "$state"; then
    # Salir: restaurar los valores de la config
    grep -vx -- "$ws" "$state" > "$state.tmp"; mv "$state.tmp" "$state"
    bs=$(opt general:border_size)
    border=true; [ "$bs" = "0" ] && border=false
    hyprctl keyword workspace "$ws, gapsin:$(opt general:gaps_in), gapsout:$(opt general:gaps_out), bordersize:$bs, border:$border, rounding:true" >/dev/null
    setprop_all "$bs"; setprop_all unset
    msg="Desactivado"
else
    echo "$ws" >> "$state"
    hyprctl keyword workspace "$ws, gapsin:0, gapsout:0, bordersize:0, border:false, rounding:false" >/dev/null
    setprop_all 0
    msg="Activado"
fi

ags request immersive $(tr '\n' ' ' < "$state") >/dev/null 2>&1
notify-send -t 1500 "Modo inmersivo" "$msg (workspace $ws)" 2>/dev/null
exit 0
