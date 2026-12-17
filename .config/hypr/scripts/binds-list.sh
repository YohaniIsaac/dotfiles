#!/usr/bin/env bash
# binds-list.sh — La lista de atajos de Hyprland en Rofi (Super + /). Lee los atajos que el compositor tiene
# registrados (`hyprctl binds -j`) y la descripción "Sección: texto" que lleva cada uno en config/binds.lua: no
# parsea ningún archivo de configuración y muestra siempre lo que de verdad está activo. Los atajos de ratón y
# las teclas multimedia (XF86…) no se listan. Reemplaza a keybindings.sh (que leía los .conf).
#
#   binds-list.sh          lo muestra en Rofi
#   binds-list.sh --print  lo imprime (para probarlo sin abrir nada)

# Modificadores de la máscara de Hyprland: SUPER 64, ALT 8, CTRL 4, SHIFT 1.
rows=$(hyprctl binds -j | jq -r '
    def has($bit): (.modmask / $bit | floor) % 2 == 1;
    .[]
    | select(.has_description and (.mouse | not) and (.key | test("^(mouse|XF86)"; "i") | not))
    | ([ (if has(64) then "SUPER" else empty end),
         (if has(8) then "ALT" else empty end),
         (if has(4) then "CTRL" else empty end),
         (if has(1) then "SHIFT" else empty end),
         (.key | ascii_upcase) ] | join(" + ")) as $keys
    | (.description | capture("^(?<section>[^:]+): (?<text>.*)$")) as $d
    | [$keys, "[" + $d.section + "]", $d.text] | @tsv')

output=""
while IFS=$'\t' read -r keys section text; do
    output+="$(printf '%-32s  %-18s %s' "$keys" "$section" "$text")"$'\n'
done <<< "$rows"

if [[ -z "${rows//[$'\t\n ']/}" ]]; then
    notify-send "Atajos" "No se encontraron atajos con descripción" 2>/dev/null
    exit 1
fi

if [[ "${1:-}" == --print ]]; then
    printf '%s' "$output"
    exit 0
fi

printf '%s' "$output" | rofi \
    -dmenu \
    -i \
    -p "  Atajos" \
    -theme ~/.config/rofi/config.rasi \
    -no-custom \
    -font "monospace 10"
