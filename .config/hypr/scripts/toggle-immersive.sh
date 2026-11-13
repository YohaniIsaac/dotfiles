#!/usr/bin/env bash
# toggle-immersive.sh [workspace | --reapply] — Modo inmersivo del workspace (por defecto el activo): sin gaps,
# sin sombras, sin esquinas redondeadas y sin barra, de modo que las ventanas en mosaico ocupan la pantalla
# entera. Conserva un borde finísimo (IMMERSIVE_BORDER, 1 px por defecto; 0 = ninguno) solo para ver cuál
# ventana tiene el foco: acento en la que lo tiene y negro en las demás (los colores están en
# windowrules.conf, regla "immersive-frame"). Siguen siendo mosaico normal: se pueden redimensionar
# (Super+Ctrl+hjkl, Super+clic derecho), mover y cerrar.
#
#   toggle-immersive.sh            alterna el workspace activo
#   toggle-immersive.sh <id>       alterna ese workspace
#   toggle-immersive.sh --reapply  vuelve a aplicar el modo a todos los de la lista. Hace falta tras recargar
#                                  Hyprland (`hyprctl reload`, o guardar cualquier .conf: se recarga solo),
#                                  porque la recarga borra las reglas de workspace.
#
# Cómo funciona:
#  · Regla de workspace: gaps a 0, grosor del borde, esquinas cuadradas y sin sombra. Se aplica sola a las
#    ventanas que se abren después, pero NO reacomoda las que ya están abiertas.
#  · Etiqueta "immersive" en cada ventana del workspace: la regla "immersive-frame" de windowrules.conf (colores
#    del borde por foco) se evalúa con ella, y poner o quitar una etiqueta hace que Hyprland reevalúe esa
#    ventana (grosor, redondeo y sombra de la regla de workspace incluidos) y recalcule el layout. Poner una
#    etiqueta que la ventana ya tiene no reevalúa nada: por eso se quita y se pone.
#  · El borde se reserva igual en todas las ventanas aunque no tengan el foco (negro, no ausente): quitarlo
#    solo a las demás las redimensionaría en cada cambio de foco y las terminales redibujarían sus TUI.
#  · Las etiquetas sobreviven a una recarga de Hyprland (los colores siguen), la regla de workspace no.
#  · Una ventana abierta dentro del modo tiene gaps, grosor, esquinas y sombra desde el primer fotograma y
#    solo le falta el color por foco hasta la próxima pulsación o `--reapply`.
#
# Estado: ids de workspace en $XDG_RUNTIME_DIR/hypr-immersive. Los valores normales se leen de la config en
# vivo (getoption). La barra la oculta AGS (`ags request immersive <ids>`); si AGS no responde, el resto igual
# se aplica.
set -u

state="${XDG_RUNTIME_DIR:-/tmp}/hypr-immersive"
touch "$state"

border_px="${IMMERSIVE_BORDER:-1}"
[[ "$border_px" =~ ^[0-9]+$ ]] || border_px=1

opt() { hyprctl getoption "$1" -j | jq -r '.int // .custom // .float' | awk '{print $1}'; }
ws_windows() { hyprctl clients -j | jq -r --argjson w "$1" '.[]|select(.workspace.id==$w)|.address'; }
tag_off() { hyprctl dispatch -- tagwindow "-immersive address:$1" >/dev/null; }   # `--`: si no, hyprctl toma el "-" por una opción suya
tag_on()  { hyprctl dispatch tagwindow "+immersive address:$1" >/dev/null; }

enter() {         # $1 = workspace
    local a border=true
    [ "$border_px" = 0 ] && border=false
    hyprctl keyword workspace "$1, gapsin:0, gapsout:0, bordersize:$border_px, border:$border, rounding:false, shadow:false" >/dev/null
    for a in $(ws_windows "$1"); do tag_off "$a"; tag_on "$a"; done
}

leave() {         # $1 = workspace: restaurar los valores de la config
    local a bs border=true shadow=false
    bs=$(opt general:border_size)
    [ "$bs" = 0 ] && border=false
    [ "$(opt decoration:shadow:enabled)" = 1 ] && shadow=true
    hyprctl keyword workspace "$1, gapsin:$(opt general:gaps_in), gapsout:$(opt general:gaps_out), bordersize:$bs, border:$border, rounding:true, shadow:$shadow" >/dev/null
    for a in $(ws_windows "$1"); do tag_off "$a"; done
}

sync_bar() { ags request immersive $(tr '\n' ' ' < "$state") >/dev/null 2>&1; }

if [ "${1:-}" = "--reapply" ]; then
    mapfile -t ids < "$state"
    for w in "${ids[@]}"; do
        [[ "$w" =~ ^-?[0-9]+$ ]] && enter "$w"
    done
    sync_bar
    exit 0
fi

ws="${1:-$(hyprctl activeworkspace -j | jq -r .id)}"
[[ "$ws" =~ ^-?[0-9]+$ ]] || exit 1

if grep -qx -- "$ws" "$state"; then
    grep -vx -- "$ws" "$state" > "$state.tmp"; mv "$state.tmp" "$state"
    leave "$ws"
    msg="Desactivado"
else
    echo "$ws" >> "$state"
    enter "$ws"
    msg="Activado"
fi

sync_bar
notify-send -t 1500 "Modo inmersivo" "$msg (workspace $ws)" 2>/dev/null
exit 0
