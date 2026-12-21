#!/bin/bash
# machine-setup.sh — Prepara lo que es propio de cada máquina y no está en git: los colores por defecto de
# Matugen (~/.config/matugen/apply-defaults.sh). El perfil de monitores no necesita nada: lib/host.lua lo elige
# solo (hosts/<hostname>.lua, o el nombre que haya en ~/.config/hypr/host).
#
# Solo crea lo que falta; nunca pisa. Lo llaman install.sh y el autostart (en cada inicio de sesión).

colors=$("$HOME/.config/matugen/apply-defaults.sh")
[[ -n "$colors" ]] && echo "$colors"

# Dentro de Hyprland hay que recargar para que tome lo recién creado
if [[ -n "$colors" && -n "$HYPRLAND_INSTANCE_SIGNATURE" ]]; then
  hyprctl reload >/dev/null
fi

exit 0
