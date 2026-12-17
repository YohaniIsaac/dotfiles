-- Máquina sin archivo propio en hosts/. Todo automático.
-- Para darle su propia configuración: copia este archivo como hosts/<hostname>.lua (o define
-- HYPR_HOST para probar otro perfil sin cambiar el hostname).

---@type HostProfile
return {
    monitors = {
        { output = "", mode = "preferred", position = "auto", scale = "auto" },
    },
    roles = { "eDP-1" },
}
