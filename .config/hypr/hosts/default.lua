-- Máquina sin archivo propio en hosts/. Todo automático.
-- Para darle su propia configuración: copia este archivo como hosts/<hostname>.lua. Si el hostname no va a
-- coincidir, escribe el nombre del perfil en ~/.config/hypr/host (no se versiona); y para probar otro perfil
-- sin tocar nada, define HYPR_HOST.

---@type HostProfile
return {
    monitors = {
        { output = "", mode = "preferred", position = "auto", scale = "auto" },
    },
    roles = { "eDP-1" },
}
