#!/usr/bin/env bash
# desktop-defaults.sh — ajustes de escritorio que NO viven en archivos del repo:
#   · gsettings (dconf): Nautilus muestra los ocultos, modo oscuro para las apps libadwaita y el selector de
#     archivos GTK (el de Brave) con ocultos visibles. NO se fija la vista de Nautilus (lista o cuadrícula):
#     Nautilus la reescribe cada vez que se cambia con el botón de la barra, así que es del usuario.
#   · aplicaciones por defecto (~/.config/mimeapps.list): carpetas → Nautilus, imágenes → image-open.
#     mimeapps.list no va a git porque los programas lo reescriben (Brave, xdg-settings, Claude Code).
# Idempotente: solo cambia lo que difiere y lo cuenta. Lo corre install.sh y se puede repetir a mano.
# gsettings necesita la sesión D-Bus del usuario; sin ella NO se escribe nada (sin bus, gsettings «guarda»
# en memoria y no persiste) y se avisa. Si se corrió desde un TTY, repetir dentro de Hyprland.
set -u

cambios=0

gset() {   # gset <esquema> <clave> <valor-GVariant>
    local schema=$1 key=$2 want=$3 cur
    if ! gsettings list-keys "$schema" >/dev/null 2>&1; then
        echo "   - $schema no existe (¿falta el paquete?): $key sin tocar"
        return 0
    fi
    cur=$(gsettings get "$schema" "$key")
    if [ "$cur" = "$want" ]; then
        echo "   = $schema $key ya es $want"
    elif gsettings set "$schema" "$key" "$want"; then
        echo "   + $schema $key: $cur -> $want"
        cambios=$((cambios + 1))
    else
        echo "   ! no pude poner $schema $key" >&2
    fi
}

mime() {   # mime <archivo.desktop> <tipo>...   asocia cada tipo MIME a esa aplicación
    local desk=$1 t cur; shift
    if [ ! -f "$HOME/.local/share/applications/$desk" ] && [ ! -f "/usr/share/applications/$desk" ]; then
        echo "   - $desk no está instalado: $* sin tocar"
        return 0
    fi
    for t in "$@"; do
        cur=$(xdg-mime query default "$t" 2>/dev/null)
        if [ "$cur" = "$desk" ]; then
            echo "   = $t ya abre con $desk"
        elif xdg-mime default "$desk" "$t"; then
            echo "   + $t: ${cur:-<nada>} -> $desk"
            cambios=$((cambios + 1))
        else
            echo "   ! no pude asociar $t a $desk" >&2
        fi
    done
}

echo "==> gsettings"
# El bus de usuario suele estar en $XDG_RUNTIME_DIR/bus aunque la variable no esté exportada (TTY, ssh).
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
fi
if ! command -v gsettings >/dev/null 2>&1; then
    echo "   gsettings no está instalado: se omite."
elif [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ "${GSETTINGS_BACKEND:-}" != "keyfile" ]; then
    echo "   No hay sesión D-Bus de usuario: se omite. Repite este script dentro de Hyprland."
else
    gset org.gnome.nautilus.preferences show-hidden-files true
    gset org.gnome.desktop.interface color-scheme "'prefer-dark'"
    gset org.gtk.Settings.FileChooser show-hidden true
fi

echo "==> Aplicaciones por defecto"
if command -v xdg-mime >/dev/null 2>&1; then
    mime org.gnome.Nautilus.desktop inode/directory
    mime image-open.desktop image/svg+xml image/png image/jpeg image/gif image/webp image/avif image/bmp
else
    echo "   xdg-mime no está instalado (paquete xdg-utils): se omite."
fi

echo "==> Listo ($cambios cambio(s))"
