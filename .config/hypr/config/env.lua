-- Variables de entorno de todo lo que lance Hyprland.
-- XDG_CURRENT_DESKTOP y XDG_SESSION_TYPE no se fijan aquí: SDDM y Hyprland ya las ponen.
local env = {
    -- Cursor
    XCURSOR_SIZE = "24",
    HYPRCURSOR_SIZE = "24",

    -- Toolkits en Wayland
    GDK_BACKEND = "wayland",
    SDL_VIDEODRIVER = "wayland",
    CLUTTER_BACKEND = "wayland",
    QT_QPA_PLATFORM = "wayland;xcb",
    QT_QPA_PLATFORMTHEME = "gtk3",
    QT_WAYLAND_DISABLE_WINDOWDECORATION = "1",

    -- SDDM la deja en minúsculas ("hyprland"); aquí se fija como la escribe el resto de la configuración
    XDG_SESSION_DESKTOP = "Hyprland",

    -- Las apps de KDE (kio…) fuera de Plasma no conocen las aplicaciones instaladas sin un menú de
    -- aplicaciones: sin esto "Abrir con" sale vacío. El menú lo genera el paquete archlinux-xdg-menu
    -- (/etc/xdg/menus/arch-applications.menu); tras instalarlo:
    --   XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental
    XDG_MENU_PREFIX = "arch-",
}

for name, value in pairs(env) do
    hl.env(name, value)
end
