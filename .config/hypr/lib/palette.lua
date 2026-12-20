--- Paleta de colores de Matugen para la config (la usan config/look.lua y config/rules.lua).
---
--- Es colors.lua, que Matugen genera en cada máquina según su wallpaper y NO se versiona. Si todavía no existe (un
--- clon recién bajado, antes de que machine-setup.sh y Matugen corran), usa la paleta por defecto del repo,
--- matugen/defaults/hypr-colors.lua (la del wallpaper versionado): así la config carga completa desde el primer
--- inicio de sesión, sin errores y sin esperar una recarga. Lo mismo vale si colors.lua existe pero está roto
--- (ahí además avisa).

---@alias Palette table<string, string> color `rgba(rrggbbaa)` por nombre de Material You (primary, surface…)

--- Carpeta de la configuración que se está cargando (la que contiene lib/palette.lua).
---@return string?
local function config_dir()
    return debug.getinfo(1, "S").source:match("^@(.*)/lib/palette%.lua$")
end

---@return Palette
local function load()
    local ok, palette = pcall(require, "colors")
    if ok and type(palette) == "table" then
        return palette
    end
    -- Que falte es lo esperado en una máquina nueva y no se avisa; que exista y falle, sí.
    if not ok and not tostring(palette):find("module 'colors' not found", 1, true) then
        hl.notification.create({ text = "colors.lua: " .. tostring(palette), timeout = 15000, icon = "error" })
    end

    local dir = config_dir()
    local chunk = dir and loadfile(dir .. "/../matugen/defaults/hypr-colors.lua")
    local default = chunk and chunk()
    if type(default) ~= "table" then
        error("sin paleta: no hay hypr/colors.lua ni matugen/defaults/hypr-colors.lua", 0)
    end
    return default
end

return load()
