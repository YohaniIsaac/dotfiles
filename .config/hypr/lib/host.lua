--- Perfil de la máquina: qué monitores tiene y cuál es el rol de cada uno.
--- Los perfiles son datos puros en hosts/<nombre>.lua; aquí solo se elige cuál aplicar.
---
--- Orden de búsqueda: $HYPR_HOST (para probar otra máquina) → hostname → "default".

---@class HostProfile
---@field monitors HL.MonitorSpec[] reglas para `hl.monitor`
---@field roles string[] salida de cada rol de monitor, en orden: el 1.º es el principal

local host = {}

local FALLBACK = "default"
local EMPTY = { monitors = {}, roles = {} }

---@param path string
---@return string?
local function read_first_line(path)
    local file = io.open(path, "r")
    if not file then
        return nil
    end
    local line = file:read("l")
    file:close()
    return line
end

--- Carga hosts/<name>.lua. Si no existe devuelve nil sin ruido; si existe pero falla, avisa.
---@param name string
---@return HostProfile?
local function load_profile(name)
    local module = "hosts." .. name
    local ok, result = pcall(require, module)
    if ok then
        return result
    end
    if not tostring(result):find("module '" .. module .. "' not found", 1, true) then
        hl.notification.create({
            text = ("hosts/%s.lua: %s"):format(name, tostring(result)),
            timeout = 15000,
            icon = "error",
        })
    end
    return nil
end

---@return string
function host.name()
    local name = os.getenv("HYPR_HOST") or read_first_line("/etc/hostname") or FALLBACK
    return (name:gsub("%s+", ""))
end

local profile ---@type HostProfile?

---@return HostProfile
function host.profile()
    profile = profile or load_profile(host.name()) or load_profile(FALLBACK) or EMPTY
    return profile
end

return host
