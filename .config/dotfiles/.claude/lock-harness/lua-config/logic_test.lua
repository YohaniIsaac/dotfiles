-- logic_test.lua <directorio_de_config> : pruebas de lib/* con un `hl` simulado con estado.
-- Se ejecuta con HYPR_HOST=<perfil> para cada perfil (los resultados esperados dependen de los roles) y con
-- HYPR_IMMERSIVE_STATE=<archivo temporal>, para que lib/immersive.lua no toque el estado de la sesión real.
-- check.sh static lo corre con los tres perfiles.
local config_dir = assert(arg[1])
package.path = config_dir .. "/?.lua;" .. config_dir .. "/?/init.lua;" .. package.path

local failures, passes = 0, 0
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        print("FALLO: " .. name .. (detail and ("  -> " .. detail) or ""))
    end
end

local function dsp_proxy(path)
    return setmetatable({}, {
        __index = function(_, k) return dsp_proxy(path .. "." .. k) end,
        __call = function(_, ...) return { dsp = path, args = { ... } } end,
    })
end

-- estado simulado
local S
local function reset(state)
    S = { calls = {}, execs = {}, notes = {}, configs = {}, rules = {}, workspaces = state.workspaces or {}, monitors = state.monitors, active = state.active,
          active_ws = state.active_ws,
          window = state.window, windows = state.windows or {}, workspace = state.workspace,
          cfg = state.cfg or {}, cross = state.cross }
end

hl = {
    dsp = dsp_proxy("dsp"),
    dispatch = function(d)
        S.calls[#S.calls + 1] = d
        local a = d.args[1] or {}
        if d.dsp == "dsp.focus" and a.direction and S.cross then S.active = S.cross end   -- el foco cruza de monitor
        if d.dsp == "dsp.focus" and a.monitor then S.active = a.monitor end
    end,
    get_active_monitor = function()
        if S.active then return { name = S.active, active_workspace = S.active_ws and { id = S.active_ws } or nil } end
    end,
    get_monitors = function()
        local out = {}
        for _, n in ipairs(S.monitors) do out[#out + 1] = { name = n } end
        return out
    end,
    get_active_window = function() return S.window end,
    get_active_workspace = function() return S.workspace end,
    get_workspace_windows = function(id) return S.windows[id] or {} end,
    get_workspace = function(id)
        local mon = S.workspaces and S.workspaces[id]
        if mon then return { id = id, monitor = { name = mon } } end
    end,
    workspace_rule = function(spec) S.rules[#S.rules + 1] = spec end,
    exec_scheduled_prop_refresh_immediately = function() end,
    get_config = function(key) return S.cfg[key] end,
    config = function(t) S.configs[#S.configs + 1] = t end,
    exec_cmd = function(c) S.execs[#S.execs + 1] = c end,
    notification = { create = function(o) S.notes[#S.notes + 1] = o end },
}
setmetatable(_G, { __newindex = function(_, k) error("GLOBAL ESCRITO: " .. k, 2) end,
                   __index = function(_, k) error("GLOBAL LEÍDO: " .. k, 2) end })

local host = require("lib.host")
local workspaces = require("lib.workspaces")
local windows = require("lib.windows")
local display = require("lib.display")

local roles = host.profile().roles
print(("perfil: %s · roles: %s"):format(host.name(), table.concat(roles, ", ")))
local function call_str(c) return c.dsp:gsub("^dsp%.", "") .. ":" .. (function(a)
    if a == nil then return "" end
    local keys = {}
    for k, v in pairs(a) do keys[#keys + 1] = k .. "=" .. tostring(type(v) == "table" and (v.name or "obj") or v) end
    table.sort(keys); return table.concat(keys, ",")
end)(c.args[1]) end
local function seq() local t = {} for i, c in ipairs(S.calls) do t[i] = call_str(c) end return table.concat(t, " | ") end

-- ---- workspaces por monitor -----------------------------------------------------------------
local r1, r2, r3 = roles[1], roles[2], roles[3]
local first_of = { [r1] = 1, [r2 or "?"] = 11, [r3 or "?"] = 21 }

reset({ monitors = roles, active = r1 })
workspaces.focus(3)()
check("focus(3) en el rol 1: el workspace aún no existe → solo enfoca (sin aviso de «Workspace not found»)",
    seq() == "focus:workspace=3", seq())
reset({ monitors = roles, active = r1, workspaces = { [3] = (r2 or r1) } })
workspaces.focus(3)()
check("focus(3) con el workspace 3 existente en OTRO monitor: lo ancla y enfoca",
    r2 == nil or seq() == ("workspace.move:monitor=%s,workspace=3 | focus:workspace=3"):format(r1), seq())
reset({ monitors = roles, active = r1, workspaces = { [3] = r1 } })
workspaces.focus(3)()
check("focus(3) con el workspace 3 ya en este monitor: no lo mueve", seq() == "focus:workspace=3", seq())

if r2 then
    reset({ monitors = roles, active = r2 })
    workspaces.focus(10)()
    check("focus(10) en el rol 2 va al 20", seq() == "focus:workspace=20", seq())
    reset({ monitors = roles, active = r2 })
    workspaces.move_window(1)()
    check("move_window(1) en el rol 2 va al 11 (y mueve la ventana)", seq() == "window.move:workspace=11", seq())
end
if r3 then
    reset({ monitors = roles, active = r3 })
    workspaces.move_window(10)()
    check("move_window(10) en el rol 3 va al 30", seq() == "window.move:workspace=30", seq())
end
reset({ monitors = roles, active = "HDMI-A-9" })
workspaces.focus(4)()
check("un monitor sin rol usa el bloque 1–10", seq() == "focus:workspace=4", seq())
reset({ monitors = roles, active = nil })
workspaces.focus(4)()
check("sin monitor activo no hace nada", #S.calls == 0)

-- cycle: siguiente/anterior dentro del bloque del monitor activo, con vuelta en los extremos (la rueda de la barra)
reset({ monitors = roles, active = r1, active_ws = 3 }); workspaces.cycle(1)()
check("cycle(+1) de 3 va al 4", seq() == "focus:workspace=4", seq())
reset({ monitors = roles, active = r1, active_ws = 3 }); workspaces.cycle(-1)()
check("cycle(-1) de 3 va al 2", seq() == "focus:workspace=2", seq())
reset({ monitors = roles, active = r1, active_ws = 10 }); workspaces.cycle(1)()
check("cycle(+1) del último del bloque vuelve al primero", seq() == "focus:workspace=1", seq())
reset({ monitors = roles, active = r1, active_ws = 1 }); workspaces.cycle(-1)()
check("cycle(-1) del primero salta al último", seq() == "focus:workspace=10", seq())
reset({ monitors = roles, active = r1, active_ws = 31 }); workspaces.cycle(1)()
check("cycle desde un workspace que no es del bloque vuelve al principio del bloque", seq() == "focus:workspace=1", seq())
reset({ monitors = roles, active = r1, active_ws = 3, workspaces = { [4] = (r2 or "OTRO") } }); workspaces.cycle(1)()
check("cycle ancla el destino si ya existe en otro monitor", seq() == ("workspace.move:monitor=%s,workspace=4 | focus:workspace=4"):format(r1), seq())
reset({ monitors = roles, active = nil }); workspaces.cycle(1)()
check("cycle sin monitor activo no hace nada", #S.calls == 0)
if r2 then
    reset({ monitors = roles, active = r2, active_ws = 20 }); workspaces.cycle(1)()
    check("cycle en el rol 2 da la vuelta dentro de 11–20", seq() == "focus:workspace=11", seq())
end

reset({ monitors = roles, active = r1 })
workspaces.focus_monitor(1)()
check("focus_monitor(1)", seq() == "focus:monitor=" .. r1, seq())
reset({ monitors = roles, active = r1 })
workspaces.focus_monitor(3)()
check("focus_monitor(3) " .. (r3 and "enfoca el rol 3" or "sin rol 3 no hace nada"),
    r3 and seq() == "focus:monitor=" .. r3 or (not r3 and #S.calls == 0), seq())
reset({ monitors = roles, active = r1 })
workspaces.send_window_to_monitor(2)()
check("send_window_to_monitor(2) " .. (r2 and "" or "(sin rol 2: nada)"),
    r2 and seq() == "window.move:monitor=" .. r2 or (not r2 and #S.calls == 0), seq())

if r2 then
    reset({ monitors = roles, active = r1 }); workspaces.toggle_main_monitors()()
    check("toggle desde el principal → rol 2", seq() == "focus:monitor=" .. r2, seq())
    reset({ monitors = roles, active = r2 }); workspaces.toggle_main_monitors()()
    check("toggle desde el rol 2 → principal", seq() == "focus:monitor=" .. r1, seq())
    if r3 then
        reset({ monitors = roles, active = r3 }); workspaces.toggle_main_monitors()()
        check("toggle desde el rol 3 → principal (como el script)", seq() == "focus:monitor=" .. r1, seq())
    end
else
    reset({ monitors = roles, active = r1 }); workspaces.toggle_main_monitors()()
    check("toggle con un solo rol no hace nada", #S.calls == 0)
end

-- repair: con todos conectados → mueve todos los bloques y luego enfoca cada monitor + su primer ws
local misplaced = { [3] = r3 or r1, [4] = r1 }   -- 3 está en otro monitor (si hay rol 3), 4 ya está donde toca
reset({ monitors = roles, active = r1, workspaces = misplaced }); workspaces.repair()
local moves, focuses = 0, {}
for _, c in ipairs(S.calls) do
    if c.dsp == "dsp.workspace.move" then moves = moves + 1 else focuses[#focuses + 1] = call_str(c) end
end
check("repair solo mueve los workspaces que existen en el monitor equivocado", moves == (r3 and 1 or 0), tostring(moves))
local expect = {}
for role, out in ipairs(roles) do
    expect[#expect + 1] = "focus:monitor=" .. out
    expect[#expect + 1] = "focus:workspace=" .. ((role - 1) * 10 + 1)
end
check("repair enfoca monitor y primer ws de cada rol, en orden", table.concat(focuses, " | ") == table.concat(expect, " | "),
    table.concat(focuses, " | "))
reset({ monitors = { r1 }, active = r1 }); workspaces.repair()
local only = 0
for _, c in ipairs(S.calls) do if c.dsp == "dsp.workspace.move" then only = only + 1 end end
check("repair salta los monitores no conectados", only == 0, tostring(only))

-- ---- foco sin saltar de monitor -----------------------------------------------------------------
local win_a = { address = "0xA" }
reset({ monitors = roles, active = r1, window = win_a, cross = (r2 or "OTRO") })
windows.focus_within_monitor("right")()
check("si el foco cruza de monitor vuelve a la ventana previa",
    S.calls[#S.calls].dsp == "dsp.focus" and S.calls[#S.calls].args[1].window == win_a, seq())
reset({ monitors = roles, active = r1, window = win_a })      -- sin cruce
windows.focus_within_monitor("left")()
check("si no cruza, solo mueve el foco", #S.calls == 1 and S.calls[1].args[1].direction == "left", seq())
reset({ monitors = roles, active = r1, window = nil, cross = "OTRO" })   -- monitor vacío
windows.focus_within_monitor("up")()
check("sin ventana previa no intenta volver", #S.calls == 1, seq())

-- ---- todo flotante -------------------------------------------------------------------------------
local w1, w2 = { address = "0x1" }, { address = "0x2" }
reset({ monitors = roles, active = r1, workspace = { id = 2 }, windows = { [2] = { w1, w2 } } })
windows.toggle_float_all()
check("toggle_float_all activa: flota las dos ventanas",
    #S.calls == 2 and S.calls[1].args[1].action == "enable" and S.calls[2].args[1].window == w2, seq())
local newwin = { address = "0x3", workspace = { id = 2 } }
S.calls = {}; windows.float_on_open(newwin)
check("float_on_open flota ventanas nuevas del workspace en el modo", #S.calls == 1 and S.calls[1].args[1].action == "enable")
S.calls = {}; windows.float_on_open({ address = "0x4", workspace = { id = 3 } })
check("float_on_open ignora otros workspaces", #S.calls == 0)
S.calls = {}; windows.float_on_open({ address = "0x5" })
check("float_on_open ignora ventanas sin workspace", #S.calls == 0)
windows.toggle_float_all()
local disabled = 0
for _, c in ipairs(S.calls) do if c.args[1].action == "disable" then disabled = disabled + 1 end end
check("toggle_float_all desactiva: devuelve las dos al mosaico", disabled == 2, tostring(disabled))
S.calls = {}; windows.float_on_open(newwin)
check("tras desactivar, float_on_open ya no flota", #S.calls == 0)

-- ---- pantalla ------------------------------------------------------------------------------------
reset({ cfg = { ["cursor.zoom_factor"] = 1.0 } }); display.zoom_by(0.5)()
check("zoom +0.5 desde 1.0 → 1.5", S.configs[1].cursor.zoom_factor == 1.5, tostring(S.configs[1] and S.configs[1].cursor.zoom_factor))
reset({ cfg = { ["cursor.zoom_factor"] = 10.0 } }); display.zoom_by(0.5)()
check("zoom no pasa de 10 (límite de Hyprland)", S.configs[1].cursor.zoom_factor == 10)
reset({ cfg = { ["cursor.zoom_factor"] = 1.0 } }); display.zoom_by(-0.5)()
check("zoom no baja de 1", S.configs[1].cursor.zoom_factor == 1)
reset({}); display.reset_zoom()
check("reset_zoom → 1", S.configs[1].cursor.zoom_factor == 1)
reset({ cfg = { ["animations.enabled"] = true } }); display.toggle_animations()
check("toggle_animations apaga si estaban encendidas", S.configs[1].animations.enabled == false and S.execs[1]:find("Desactivadas", 1, true) ~= nil, S.execs[1])
reset({ cfg = { ["animations.enabled"] = false } }); display.toggle_animations()
check("toggle_animations enciende si estaban apagadas", S.configs[1].animations.enabled == true and S.execs[1]:find("Activadas", 1, true) ~= nil, S.execs[1])


-- ---- modo inmersivo -------------------------------------------------------------------------------
package.loaded["lib.immersive"] = nil
local immersive = require("lib.immersive")
local winA, winB = { address = "0xA" }, { address = "0xB" }
reset({ monitors = roles, active = r1, workspace = { id = 4 }, windows = { [4] = { winA, winB } },
        cfg = { ["general.gaps_in"] = { top = 5, left = 5, right = 5, bottom = 5 }, ["general.gaps_out"] = { top = 20, left = 20, right = 20, bottom = 20 }, ["general.border_size"] = 2 } })
immersive.toggle()
local r = S.rules[1]
check("inmersivo: activar crea la regla (gaps 0, borde 1, sin esquinas ni sombra)",
    r and r.workspace == "4" and r.gaps_in == 0 and r.gaps_out == 0 and r.border_size == 1 and r.no_border == false and r.no_rounding and r.no_shadow, r and tostring(r.workspace))
local retags = 0
for _, c in ipairs(S.calls) do if c.dsp == "dsp.window.tag" then retags = retags + 1 end end
check("inmersivo: quita y pone la etiqueta a cada ventana (4 llamadas para 2 ventanas)", retags == 4, tostring(retags))
check("inmersivo: avisa a la barra y a swaync", S.execs[1] == "ags request immersive 4" and S.execs[2]:find("Activado (workspace 4)", 1, true) ~= nil, tostring(S.execs[1]) .. " | " .. tostring(S.execs[2]))
S.calls, S.execs, S.rules = {}, {}, {}
immersive.on_open({ address = "0xC", workspace = { id = 4 } })
check("inmersivo: una ventana nueva del workspace toma la etiqueta", #S.calls == 1 and S.calls[1].args[1].tag == "+immersive")
S.calls = {}; immersive.on_open({ address = "0xD", workspace = { id = 9 } })
check("inmersivo: una ventana de otro workspace no", #S.calls == 0)
S.calls = {}; immersive.on_move({ address = "0xE" }, { id = 9 })
check("inmersivo: una ventana movida a un workspace normal pierde la etiqueta", #S.calls == 1 and S.calls[1].args[1].tag == "-immersive")
S.calls = {}; immersive.on_move({ address = "0xE" }, { id = 4 })
check("inmersivo: una ventana movida a uno inmersivo la recibe", #S.calls == 1 and S.calls[1].args[1].tag == "+immersive")
S.calls, S.execs, S.rules = {}, {}, {}
immersive.reapply()
check("inmersivo: reapply rehace la regla y avisa a la barra", #S.rules == 1 and S.rules[1].workspace == "4" and S.execs[1] == "ags request immersive 4", tostring(S.execs[1]))
S.calls, S.execs, S.rules = {}, {}, {}
immersive.toggle()
r = S.rules[1]
check("inmersivo: desactivar restaura gaps y borde de la configuración",
    r and r.gaps_in.top == 5 and r.gaps_out.top == 20 and r.border_size == 2 and r.no_border == false and r.no_rounding == false and r.no_shadow == false)
check("inmersivo: desactivar avisa", S.execs[1] == "ags request immersive " and S.execs[2]:find("Desactivado (workspace 4)", 1, true) ~= nil, tostring(S.execs[1]))
local tag_off = 0
for _, c in ipairs(S.calls) do if c.dsp == "dsp.window.tag" and c.args[1].tag == "-immersive" then tag_off = tag_off + 1 end end
check("inmersivo: desactivar quita la etiqueta a las dos ventanas", tag_off == 2, tostring(tag_off))
S.calls, S.rules = {}, {}; immersive.reapply()
check("inmersivo: reapply sin workspaces activos no hace nada", #S.rules == 0 and #S.calls == 0)

-- ---- yazi -------------------------------------------------------------------------------------------
local function yz(opts) return { address = opts.addr, class = "yazi-popup", floating = opts.floating, tags = opts.tags or {} } end
reset({ monitors = roles, active = r1, workspace = { id = 1 }, windows = { [1] = {} } })
windows.yazi_popup()
check("yazi 1.ª: sin popup abre uno (kitty --class yazi-popup)", #S.execs == 1 and S.execs[1]:find("kitty --class yazi-popup -e yazi", 1, true) ~= nil and S.execs[1]:find("EDITOR=", 1, true) ~= nil, tostring(S.execs[1]))
local pop = yz({ addr = "0x1", floating = true })
reset({ monitors = roles, active = r1, workspace = { id = 1 }, windows = { [1] = { pop } } })
windows.yazi_popup()
check("yazi 2.ª: con un popup flotante lo conserva (etiqueta, mosaico, foco) y no abre otro",
    #S.execs == 0 and #S.calls == 3 and S.calls[1].args[1].tag == "+yazi-kept" and S.calls[2].args[1].action == "disable" and S.calls[3].dsp == "dsp.focus", seq())
local kept = yz({ addr = "0x1", floating = false, tags = { "yazi-kept" } })
reset({ monitors = roles, active = r1, workspace = { id = 1 }, windows = { [1] = { kept } } })
windows.yazi_popup()
check("yazi 3.ª: el conservado ya no cuenta → abre uno nuevo", #S.execs == 1 and #S.calls == 0)
local floating_kept = yz({ addr = "0x2", floating = true, tags = { "yazi-kept" } })
reset({ monitors = roles, active = r1, workspace = { id = 1 }, windows = { [1] = { floating_kept } } })
windows.yazi_popup()
check("yazi: un popup flotante con yazi-kept tampoco cuenta como temporal", #S.execs == 1 and #S.calls == 0)
local other_ws = yz({ addr = "0x3", floating = true })
reset({ monitors = roles, active = r1, workspace = { id = 1 }, windows = { [1] = {}, [2] = { other_ws } } })
windows.yazi_popup()
check("yazi: un popup de OTRO workspace no se toca", #S.execs == 1 and #S.calls == 0)

print(("%d correctas, %d fallos"):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
