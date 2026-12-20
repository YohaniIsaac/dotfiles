-- Reglas de capas y de ventanas. Las reglas se evalúan de arriba abajo y la última que coincide gana.
local colors = require("lib.palette")
local immersive = require("lib.immersive")
local windows = require("lib.windows")

-- Rofi: blur en su capa
hl.layer_rule({ name = "rofi-blur", match = { namespace = "^rofi$" }, blur = true })

-- Ignorar las peticiones de maximizar de las apps
hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Arreglo del arrastre en XWayland
hl.window_rule({
    name = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- Modo inmersivo (lib/immersive.lua, Super+Shift+F): etiqueta con "immersive" las ventanas del workspace.
-- Borde de un solo color según el foco: acento en la ventana que lo tiene y negro en las demás (el espacio
-- del borde se reserva igual en todas para que cambiar el foco no las redimensione). Para un acento más
-- tenue, cualquier otro color de la paleta (colors.primary_container, colors.secondary…). El grosor se
-- cambia con BORDER_PX en lib/immersive.lua.
hl.window_rule({
    name = "immersive-frame-focused",
    match = { tag = "immersive", focus = true },
    border_color = colors.primary,
})
hl.window_rule({
    name = "immersive-frame-unfocused",
    match = { tag = "immersive", focus = false },
    border_color = colors.scrim,
})

-- image-open (~/.local/bin) abre toda imagen (SVG, PNG, JPG…) en Brave (--app) ocupando el workspace:
-- `maximize` respeta la barra y los bordes (a diferencia de `fullscreen`). La clase es
-- brave-__<ruta de la página>-Default y la página vive en $XDG_RUNTIME_DIR/image-open/.
hl.window_rule({
    name = "image-open-maximize",
    match = { class = "^brave-__.*image-open.*" },
    maximize = true,
})

-- Yazi como popup (Super+Y → windows.yazi_popup → `kitty --class yazi-popup -e yazi`): ventana
-- flotante, centrada en el monitor activo y al 75 % × 80 % de su tamaño. Los tamaños son expresiones
-- (monitor_w, monitor_h), no porcentajes. `center` descuenta la barra superior.
hl.window_rule({
    name = "yazi-popup",
    match = { class = "^yazi-popup$" },
    float = true,
    size = { "monitor_w*0.75", "monitor_h*0.8" },
    center = true,
})

-- Los workspaces en modo «todo flotante» (Super+Shift+T) flotan también las ventanas que se abran después.
hl.on("window.open", windows.float_on_open)

-- Modo inmersivo: las ventanas que llegan a un workspace inmersivo toman la etiqueta solas y, al recargar la
-- configuración (que borra las reglas dinámicas de workspace), se rehacen sus reglas.
hl.on("window.open", immersive.on_open)
hl.on("window.move_to_workspace", immersive.on_move)
hl.on("config.reloaded", immersive.reapply)
