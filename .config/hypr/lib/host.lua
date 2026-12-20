--- Perfil de la máquina: qué monitores tiene, cuál es el rol de cada uno y, si hace falta, ajustes de su hardware.
--- Los perfiles son datos puros en hosts/<nombre>.lua; aquí solo se elige cuál aplicar.
---
--- Orden de búsqueda del perfil:
---   1. $HYPR_HOST                   para probar otra máquina sin tocar nada
---   2. ~/.config/hypr/host          una línea con el nombre del perfil; NO se versiona (.gitignore). Sirve cuando el
---                                   hostname no coincide con un perfil (una laptop que aún se llama «arch», una VM…)
---   3. /etc/hostname                yt-work, yt-home…
---   4. "default"                    sin perfil propio: todo automático, solo el monitor de la laptop como principal
--- Una máquina nueva solo necesita copiar hosts/default.lua como hosts/<hostname>.lua y ajustarlo.

---@class HostProfile
---@field monitors HL.MonitorSpec[] reglas para `hl.monitor`
---@field roles string[] salida de cada rol de monitor, en orden: el 1.º es el principal
---@field config? HL.ConfigOpt opciones de `hl.config` propias del hardware de la máquina; config/misc.lua las pone encima de las comunes

local host = {}

local FALLBACK = "default"
local EMPTY = { monitors = {}, roles = {} }

--- Nombre de perfil limpio: sin espacios y sin el dominio de un nombre completo (yt-work.local → yt-work);
--- nil si queda vacío (en Lua una cadena vacía cuenta como verdadera).
---@param text string?
---@return string?
local function clean(text)
    local name = text and text:gsub("%s+", ""):match("^[^.]*")
    return name ~= "" and name or nil
end

--- Primera línea de un archivo como nombre de perfil; nil si no existe o está vacío.
---@param path string
---@return string?
local function read_name(path)
    local file = io.open(path, "r")
    if not file then
        return nil
    end
    local line = file:read("l")
    file:close()
    return clean(line)
end

--- Carpeta de la configuración que se está cargando (la que contiene lib/host.lua): así el archivo `host` viaja
--- con ella, también en las pruebas con otro HOME o con `Hyprland -c`.
---@return string?
local function config_dir()
    return debug.getinfo(1, "S").source:match("^@(.*)/lib/host%.lua$")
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
    local dir = config_dir()
    return clean(os.getenv("HYPR_HOST")) or (dir and read_name(dir .. "/host")) or read_name("/etc/hostname") or FALLBACK
end

local profile ---@type HostProfile?

---@return HostProfile
function host.profile()
    profile = profile or load_profile(host.name()) or load_profile(FALLBACK) or EMPTY
    return profile
end

return host
