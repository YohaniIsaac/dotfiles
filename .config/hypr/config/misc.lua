hl.config({
    cursor = {
        -- 0 = cursor por hardware siempre que se pueda (el valor por defecto, 2, lo desactiva si hay tearing).
        no_hardware_cursors = false,
    },

    misc = {
        -- El fondo por defecto de Hyprland (logo y texto) que se ve hasta que awww pinta el wallpaper. En 0.57
        -- vienen apagados; se fijan para conservar lo que había con 0.56. Para un fondo liso: true y true.
        disable_hyprland_logo = false,
        disable_splash_rendering = false,

        -- Si el bloqueador muere con la sesión bloqueada (pantalla "lockscreen app died"), permite que un
        -- hyprlock nuevo tome el relevo. Recuperación desde otro TTY (Ctrl+Alt+F3):
        --   hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("~/.config/hypr/scripts/lock.sh")'
        allow_session_lock_restore = true,
    },
})

-- Ajustes que dependen del hardware de esta máquina: el campo `config` de su perfil (hosts/<máquina>.lua), puesto
-- encima de lo anterior. Mismo formato que `hl.config`.
local overrides = require("lib.host").profile().config
if overrides then
    hl.config(overrides)
end
