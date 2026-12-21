#!/bin/bash
# yazi-popup.sh — Super+Y: yazi como popup y, con una segunda pulsación, como ventana fija del workspace.
#
#   1.ª pulsación  Abre yazi en una ventana flotante y centrada (clase `yazi-popup`; el tamaño y la posición
#                  salen de la regla `yazi-popup` de config/rules.lua).
#   2.ª pulsación  Con el popup abierto en este workspace, lo CONSERVA: lo pasa a mosaico, con un lugar propio
#                  entre las demás ventanas, y lo marca con la etiqueta `yazi-kept` para que deje de contar
#                  como popup temporal. (Super+T lo vuelve a flotar si se quiere.)
#   3.ª pulsación  Como el anterior ya no es un popup, abre uno nuevo.
#
# Un `exec` de Hyprland NO hereda lo que .zshrc exporta. Sin esto yazi intentaba abrir con `vi` (no está)
# y fallaba con cualquier archivo, y no encontraba `image-open` (vive en ~/.local/bin). Mismos valores que
# EDITOR/VISUAL/PATH de ~/.zshrc: si cambian allí, cambiarlos aquí. No se usa `zsh -ic`: tarda ~0,5 s e
# imprime la banda de colores del .zshrc.
export EDITOR="${EDITOR:-nvim}" VISUAL="${VISUAL:-nvim}"
export PATH="$HOME/.local/bin:$PATH"

ws=$(hyprctl activeworkspace -j | jq -r .id)

# El popup temporal de ESTE workspace: clase yazi-popup, flotante y sin la etiqueta yazi-kept.
popup=$(hyprctl clients -j | jq -r --argjson ws "$ws" '
    [ .[] | select(.class == "yazi-popup" and .floating
                   and .workspace.id == $ws
                   and ((.tags // []) | index("yazi-kept") | not)) ] | .[0].address // empty')

if [ -n "$popup" ]; then
    hyprctl dispatch tagwindow "+yazi-kept address:$popup" >/dev/null
    hyprctl dispatch settiled "address:$popup" >/dev/null
    hyprctl dispatch focuswindow "address:$popup" >/dev/null
else
    exec kitty --class yazi-popup -e yazi
fi
