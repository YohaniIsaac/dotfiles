-- Config del Hyprland ANIDADO para probar la configuración Lua REAL (~/.config/hypr) sin lanzar sus apps.
-- Carga los mismos módulos que ~/.config/hypr/hyprland.lua, salvo config.autostart (swaync, hypridle, la barra…
-- dentro del anidado serían un segundo juego de todo eso). El perfil de máquina es hosts/nested.lua (de esta
-- carpeta): se activa con HYPR_HOST=nested. Se usa con `HARNESS_CONFIG=<este archivo> harness-up.sh`.
local real = os.getenv("HOME") .. "/.config/hypr/"
package.path = real .. "?.lua;" .. real .. "?/init.lua;" .. package.path

hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        allow_session_lock_restore = true,
    },
})

-- La salida de la ventana oculta no puede presentar fotogramas: se desactiva aquí y no con un `eval` de
-- harness-up.sh, que se pierde en cada recarga.
hl.monitor({ output = "WAYLAND-1", disabled = true })

require("config.env")
require("config.monitors")
require("config.input")
require("config.look")
require("config.animations")
require("config.misc")
require("config.rules")
require("config.binds")
