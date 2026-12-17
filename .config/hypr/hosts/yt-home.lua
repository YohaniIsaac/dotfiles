-- yt-home — laptop de la casa + 1 monitor.
-- Plantilla inicial: la primera vez, revisa conectores, resolución y posición con `hyprctl monitors`
-- y ajusta este archivo (el externo quizás no es HDMI-A-1).

---@type HostProfile
return {
    monitors = {
        -- Laptop: resolución y escala automáticas
        { output = "eDP-1", mode = "preferred", position = "auto", scale = "auto" },
        -- Cualquier otro monitor (el externo): automático, a la derecha del laptop
        { output = "", mode = "preferred", position = "auto", scale = 1 },
    },

    -- Principal (el externo) 1–10 y laptop 11–20. Sin tercer rol: no hay un tercer monitor.
    roles = { "HDMI-A-1", "eDP-1" },
}
