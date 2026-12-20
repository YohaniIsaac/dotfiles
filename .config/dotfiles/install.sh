#!/usr/bin/env bash
set -euo pipefail

PACKAGES="$HOME/.config/dotfiles/packages.txt"

parse_packages() {
    grep -vE '^[[:space:]]*(#|$)' "$1"
}

# Install noto-fonts first so yay never prompts for a ttf-font provider
echo "==> Installing fonts..."
yay -S --needed --noconfirm noto-fonts noto-fonts-emoji

echo "==> Installing packages..."
parse_packages "$PACKAGES" | yay -S --needed -

# Per-machine files that are not in git: the default Matugen colors (from groot_1.jpg) and, for Hyprland
# <= 0.56 only, hypr/host.conf (by hostname). Only creates what is missing. With 0.57 (Lua) the monitor
# profile is picked at load time by hypr/lib/host.lua (hosts/<hostname>.lua).
echo "==> Machine setup..."
bash "$HOME/.config/hypr/scripts/machine-setup.sh"

# gsettings (dconf) and default apps (mimeapps.list) live outside git. gsettings needs the user D-Bus
# session: from a bare TTY the script only warns and skips it; run it again from Hyprland.
echo "==> Desktop defaults..."
bash "$HOME/.config/dotfiles/desktop-defaults.sh" || true
