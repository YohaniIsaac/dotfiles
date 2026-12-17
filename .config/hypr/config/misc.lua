hl.config({
    cursor = {
        -- 0 = cursor por hardware siempre que se pueda (el valor por defecto, 2, lo desactiva si hay tearing).
        no_hardware_cursors = false,
    },

    misc = {
        -- Si el bloqueador muere con la sesión bloqueada (pantalla "lockscreen app died"), permite que un
        -- hyprlock nuevo tome el relevo. Recuperación desde otro TTY (Ctrl+Alt+F3):
        --   hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("~/.config/hypr/scripts/lock.sh")'
        allow_session_lock_restore = true,
    },
})
