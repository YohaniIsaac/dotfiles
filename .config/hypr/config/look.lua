-- Apariencia: espacios y bordes, layout y decoración de las ventanas.
local colors = require("lib.palette")

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 20,
        border_size = 2,
        col = {
            active_border = { colors = { colors.primary, colors.primary_container }, angle = 45 },
            inactive_border = colors.outline_variant,
        },
        layout = "dwindle",
    },

    dwindle = { preserve_split = true },

    decoration = {
        rounding = 10,
        rounding_power = 2,

        -- Atenúa las ventanas sin foco para ver de un vistazo cuál lo tiene (sobre todo en el modo
        -- inmersivo). Es global: también oscurece las ventanas sin foco de los otros monitores.
        -- dim_strength es la fracción de luz que se quita (0 = nada, 1 = negro). Elegido 0.3 probando
        -- en vivo (2026-11-13).
        dim_inactive = true,
        dim_strength = 0.3,

        shadow = { enabled = true, range = 4, render_power = 3, color = "rgba(1a1a1aee)" },
        blur = { enabled = true, size = 3, passes = 1, vibrancy = 0.1696 },
    },
})
