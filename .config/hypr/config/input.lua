hl.config({
    input = {
        kb_layout = "latam",
        numlock_by_default = true,
        follow_mouse = 1,
        -- No cambiar el foco cuando el puntero solo cruza el borde de una ventana (follow_mouse = 1 sigue
        -- enfocando al entrar). Ojo: por esto los popups de la barra no se cierran por pérdida de foco, sino
        -- con una ventana de fondo (ags/widget/PopupBackdrop.tsx).
        mouse_refocus = false,
        sensitivity = 0,
        touchpad = {
            natural_scroll = false,
            disable_while_typing = false,
        },
    },
})
