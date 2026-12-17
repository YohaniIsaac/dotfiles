--- Workspaces independientes por monitor.
---
--- Cada rol de monitor (ver hosts/) tiene su propio bloque de PER_MONITOR workspaces fijos a él:
--- rol 1 → 1–10, rol 2 → 11–20, rol 3 → 21–30. `Super + N` va al N-ésimo workspace del bloque del
--- monitor que tiene el foco. Reemplaza a workspace-nav.sh, toggle-main-monitors.sh,
--- init-workspaces.sh y lib-monitors.sh: los roles ya están en memoria, sin preguntarle a hyprctl.

local host = require("lib.host")

local workspaces = {}

workspaces.PER_MONITOR = 10

--- Primer y último workspace del bloque de un rol.
---@param role integer
---@return integer first
---@return integer last
function workspaces.block(role)
    local first = (role - 1) * workspaces.PER_MONITOR + 1
    return first, first + workspaces.PER_MONITOR - 1
end

--- Primer workspace del bloque del monitor `output`. Un monitor sin rol usa 1–10, como antes.
---@param output string
---@return integer
local function first_of(output)
    for role, name in ipairs(host.profile().roles) do
        if name == output then
            return (workspaces.block(role))
        end
    end
    return 1
end

---@param role integer
---@return string?
local function output_of(role)
    return host.profile().roles[role]
end

--- Lleva el workspace `id` al monitor `output` si ya existe y está en otro (si no, enfocarlo saltaría al otro
--- monitor). Si todavía no existe no hay nada que anclar: Hyprland lo crea en su monitor según las reglas de
--- workspace, y moverlo daría un aviso («Workspace not found»).
---@param id integer
---@param output string
local function anchor(id, output)
    local workspace = hl.get_workspace(id)
    local current = workspace and workspace.monitor
    if current and current.name ~= output then
        hl.dispatch(hl.dsp.workspace.move({ workspace = id, monitor = output }))
    end
end

--- Workspace de destino: el N-ésimo del bloque del monitor activo, anclado a ese monitor.
---@param n integer
---@return integer? target
local function claim_slot(n)
    local monitor = hl.get_active_monitor()
    if not monitor then
        return nil
    end
    local target = first_of(monitor.name) + n - 1
    anchor(target, monitor.name)
    return target
end

--- Ir al N-ésimo workspace del monitor activo.
---@param n integer
---@return fun()
function workspaces.focus(n)
    return function()
        local target = claim_slot(n)
        if target then
            hl.dispatch(hl.dsp.focus({ workspace = target }))
        end
    end
end

--- Mover la ventana activa al N-ésimo workspace del monitor activo.
---@param n integer
---@return fun()
function workspaces.move_window(n)
    return function()
        local target = claim_slot(n)
        if target then
            hl.dispatch(hl.dsp.window.move({ workspace = target }))
        end
    end
end

--- Pasar al workspace siguiente (+1) o anterior (-1) del bloque del monitor activo, dando la vuelta al llegar al
--- extremo. Ningún atajo lo usa: es lo que hace la rueda sobre los puntos de workspace de la barra de AGS
--- (`hyprctl eval 'require("lib.workspaces").cycle(1)()'`; reemplaza a `workspace-nav.sh next|prev`).
---@param step integer
---@return fun()
function workspaces.cycle(step)
    return function()
        local monitor = hl.get_active_monitor()
        local current = monitor and monitor.active_workspace and monitor.active_workspace.id
        if not (monitor and current) then
            return
        end
        local first = first_of(monitor.name)
        local last = first + workspaces.PER_MONITOR - 1
        local target = current + step
        if current < first or current > last then
            target = first -- el workspace activo no es del bloque (p. ej. uno especial): volver al principio
        elseif target > last then
            target = first
        elseif target < first then
            target = last
        end
        anchor(target, monitor.name)
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end

--- Dar el foco al monitor de un rol.
---@param role integer
---@return fun()
function workspaces.focus_monitor(role)
    return function()
        local output = output_of(role)
        if output then
            hl.dispatch(hl.dsp.focus({ monitor = output }))
        end
    end
end

--- Mover la ventana activa al monitor de un rol.
---@param role integer
---@return fun()
function workspaces.send_window_to_monitor(role)
    return function()
        local output = output_of(role)
        if output then
            hl.dispatch(hl.dsp.window.move({ monitor = output }))
        end
    end
end

--- Alternar el foco entre los monitores de los roles 1 y 2.
---@return fun()
function workspaces.toggle_main_monitors()
    return function()
        local primary, secondary = output_of(1), output_of(2)
        if not (primary and secondary) then
            return
        end
        local monitor = hl.get_active_monitor()
        local on_primary = monitor ~= nil and monitor.name == primary
        hl.dispatch(hl.dsp.focus({ monitor = on_primary and secondary or primary }))
    end
end

--- Reanclar cada bloque a su monitor y dejar a la vista el primer workspace de cada uno. Los
--- monitores que no están conectados se saltan. Útil al arrancar y tras recargar Hyprland.
function workspaces.repair()
    local connected = {}
    for _, monitor in ipairs(hl.get_monitors()) do
        connected[monitor.name] = true
    end

    local roles = host.profile().roles
    for role, output in ipairs(roles) do
        if connected[output] then
            local first, last = workspaces.block(role)
            for id = first, last do
                anchor(id, output)
            end
        end
    end
    for role, output in ipairs(roles) do
        if connected[output] then
            hl.dispatch(hl.dsp.focus({ monitor = output }))
            hl.dispatch(hl.dsp.focus({ workspace = (workspaces.block(role)) }))
        end
    end
end

return workspaces
