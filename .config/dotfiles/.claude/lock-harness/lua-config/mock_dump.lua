-- mock_dump.lua <directorio_de_config> : ejecuta hyprland.lua con un `hl` simulado y vuelca en JSON
-- todo lo que la configuración registra. Los globales están prohibidos (leer o escribir uno que no
-- exista es un error): así se detecta cualquier fuga de globales, que es lo menos idiomático en Lua.
local config_dir = assert(arg[1], "falta el directorio de configuración")
package.path = config_dir .. "/?.lua;" .. config_dir .. "/?/init.lua;" .. package.path

local rec = {
    binds = {}, config = {}, env = {}, monitors = {}, ws_rules = {}, window_rules = {}, layer_rules = {},
    curves = {}, animations = {}, events = {}, exec = {}, timers = {}, notifications = {},
}

-- hl.dsp.* : cualquier ruta devuelve un descriptor { dsp = "dsp.window.close", args = {...} }
local function dsp_proxy(path)
    return setmetatable({}, {
        __index = function(_, key) return dsp_proxy(path .. "." .. key) end,
        __call = function(_, ...) return { dsp = path, args = { ... } } end,
    })
end

local function record(list)
    return function(...)
        list[#list + 1] = { ... }
        return setmetatable({}, { __index = function() return function() end end })
    end
end

local hl_api = {
    dsp = dsp_proxy("dsp"),
    bind = function(keys, action, opts)
        rec.binds[#rec.binds + 1] = { keys = keys, action = action, opts = opts or {} }
        return {}
    end,
    config = function(t) rec.config[#rec.config + 1] = t end,
    env = function(k, v) rec.env[k] = v end,
    monitor = function(spec) rec.monitors[#rec.monitors + 1] = spec end,
    workspace_rule = function(spec) rec.ws_rules[#rec.ws_rules + 1] = spec; return {} end,
    window_rule = function(spec) rec.window_rules[#rec.window_rules + 1] = spec; return {} end,
    layer_rule = function(spec) rec.layer_rules[#rec.layer_rules + 1] = spec; return {} end,
    curve = function(name, spec) rec.curves[name] = spec end,
    animation = function(spec) rec.animations[#rec.animations + 1] = spec end,
    on = function(event, fn) rec.events[#rec.events + 1] = { event = event, fn = fn }; return { remove = function() end } end,
    exec_cmd = function(cmd) rec.exec[#rec.exec + 1] = cmd end,
    timer = function(fn, opts) rec.timers[#rec.timers + 1] = { fn = fn, opts = opts }; return {} end,
    notification = { create = function(o) rec.notifications[#rec.notifications + 1] = o end },
    dispatch = function() end,
}
-- cualquier otra función de hl que la config use y el mock no conozca = fallo explícito
setmetatable(hl_api, { __index = function(_, k) error("hl." .. tostring(k) .. " no existe en el mock", 2) end })

-- Globales: solo `hl`; el resto de lo que se lea/escriba debe existir ya (biblioteca estándar).
rawset(_G, "hl", hl_api)
setmetatable(_G, {
    __newindex = function(_, k) error("GLOBAL ESCRITO: " .. tostring(k), 2) end,
    __index = function(_, k) error("GLOBAL LEÍDO sin definir: " .. tostring(k), 2) end,
})

dofile(config_dir .. "/hyprland.lua")

-- Simula el arranque: ejecuta los callbacks de hyprland.start (el mock solo registra, no lanza nada)
for _, ev in ipairs(rec.events) do
    if ev.event == "hyprland.start" then ev.fn() end
end

-- ---- JSON determinista ------------------------------------------------------------------------
local function is_array(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n == #t
end
local function esc(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
        local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
        return map[c] or string.format("\\u%04x", c:byte())
    end) .. '"'
end
local function encode(v)
    local tv = type(v)
    if tv == "nil" then return "null"
    elseif tv == "boolean" then return tostring(v)
    elseif tv == "number" then
        if math.type(v) == "integer" then return tostring(v) end
        return string.format("%.10g", v)
    elseif tv == "string" then return esc(v)
    elseif tv == "function" then return '"<function>"'
    elseif tv == "table" then
        if is_array(v) then
            local out = {}
            for i, x in ipairs(v) do out[i] = encode(x) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        local out = {}
        for _, k in ipairs(keys) do
            local val = v[k]
            if val == nil then val = v[tonumber(k)] end
            out[#out + 1] = esc(k) .. ":" .. encode(val)
        end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return '"<' .. tv .. '>"'
end

for _, e in ipairs(rec.events) do e.fn = nil end
for _, t in ipairs(rec.timers) do t.fn = nil end
rec.hyprland_start_exec_count = #rec.exec
print(encode(rec))
