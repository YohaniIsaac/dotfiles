#!/usr/bin/env bash
# dpms.sh on|off — enciende o apaga las pantallas (lo usa hypridle.conf al quedar inactivo y al volver).
case "${1:-}" in
    on)  action=enable ;;
    off) action=disable ;;
    *)   echo "uso: ${0##*/} on|off" >&2; exit 2 ;;
esac

hyprctl dispatch "hl.dsp.dpms({ action = \"$action\" })" >/dev/null
