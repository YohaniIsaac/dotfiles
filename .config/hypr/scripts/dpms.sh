#!/usr/bin/env bash
# dpms.sh on|off — enciende o apaga las pantallas (lo usa hypridle.conf al quedar inactivo y al volver).
#
# Hyprland 0.57 (config en Lua) pide `hl.dsp.dpms`; la 0.56 con hyprlang, el despachador clásico `dpms`. Se prueba
# primero el nuevo: en la versión clásica responde "Invalid dispatcher" sin efecto alguno y entonces se usa el
# clásico. Cuando ya no quede ninguna sesión con hyprlang basta la primera orden.
case "${1:-}" in
    on)  action=enable;  legacy=on ;;
    off) action=disable; legacy=off ;;
    *)   echo "uso: ${0##*/} on|off" >&2; exit 2 ;;
esac

[[ "$(hyprctl dispatch "hl.dsp.dpms({ action = \"$action\" })" 2>&1)" == ok ]] || hyprctl dispatch dpms "$legacy" >/dev/null
