-- Lo que se lanza una sola vez al iniciar Hyprland (antes `exec-once`), en este orden.
local workspaces = require("lib.workspaces")

local SCRIPTS = "~/.config/hypr/scripts/"

-- El entorno (WAYLAND_DISPLAY, HYPRLAND_INSTANCE_SIGNATURE…) no se importa aquí: Hyprland lo importa solo a
-- systemd y a D-Bus al arrancar (lo apaga HYPRLAND_NO_SD_VARS).
local COMMANDS = {
    -- Lo propio de esta máquina que no está en git (los colores por defecto de Matugen). Va primero entre
    -- los scripts: la barra de AGS no compila sin ags/colors.scss.
    SCRIPTS .. "machine-setup.sh",

    -- Wallpaper (awww) y último fondo elegido con Super+W
    SCRIPTS .. "restore-wallpaper.sh",

    "swaync", -- notificaciones
    "/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1",
    "hypridle", -- reposo y bloqueo por inactividad

    -- El bloqueo baja el brillo de la laptop y de los monitores con DDC/CI (scripts/lock-dim.sh). Si el
    -- equipo se apagó o Hyprland murió con la sesión bloqueada, esto devuelve el nivel guardado y reintenta
    -- hasta 20 s con un monitor que aún no responde. Sin nada guardado no hace nada.
    SCRIPTS .. "lock-dim.sh restore - 20",

    -- Barra de AGS. NO lanzar `ags run` directo: en frío se adelanta a pipewire/wireplumber (ver start-bar.sh).
    SCRIPTS .. "start-bar.sh",

    "wl-paste --watch cliphist store", -- historial del portapapeles
}

hl.on("hyprland.start", function()
    for _, command in ipairs(COMMANDS) do
        hl.exec_cmd(command)
    end

    -- Los monitores tardan un poco en estar listos: anclar los workspaces a los suyos cuando ya lo están.
    hl.timer(workspaces.repair, { timeout = 2000, type = "oneshot" })
end)
