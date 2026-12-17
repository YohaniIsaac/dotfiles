-- Perfil de máquina del Hyprland anidado: tres salidas virtuales en fila, una por rol, como las tres de yt-work
-- (bloques de workspaces 1–10, 11–20 y 21–30). En fila, y no en escalera, para que «foco a la derecha»
-- cruce de verdad de un monitor al siguiente y se pueda probar que `focus_within_monitor` no lo permite.
-- harness-up.sh las crea con HARNESS_OUTPUTS=3.

---@type HostProfile
return {
    monitors = {
        { output = "HEADLESS-1", mode = "1920x1080@60", position = "0x0", scale = 1 },
        { output = "HEADLESS-2", mode = "1920x1080@60", position = "1920x0", scale = 1 },
        { output = "HEADLESS-3", mode = "1920x1080@60", position = "3840x0", scale = 1 },
    },
    roles = { "HEADLESS-1", "HEADLESS-2", "HEADLESS-3" },
}
