--- Acciones sobre ventanas que Hyprland no trae hechas.

local windows = {}

--- Workspaces en modo «todo flotante» (reemplaza a `workspaceopt allfloat`, que ya no existe).
---@type table<integer, true>
local float_all = {}

--- Mover el foco en una dirección sin saltar a otro monitor: si el foco cruzaría de monitor,
--- vuelve a la ventana que lo tenía. Reemplaza a focus-within-monitor.sh.
---@param direction "left"|"right"|"up"|"down"
---@return fun()
function windows.focus_within_monitor(direction)
    return function()
        local before = hl.get_active_window()
        local monitor = hl.get_active_monitor()
        hl.dispatch(hl.dsp.focus({ direction = direction }))
        local after = hl.get_active_monitor()
        if before and monitor and after and after.name ~= monitor.name then
            hl.dispatch(hl.dsp.focus({ window = before }))
        end
    end
end

--- Alternar el modo «todo flotante» del workspace activo: pasa a flotante las ventanas que hay y las que
--- se abran después (ver float_on_open), o las devuelve al mosaico.
function windows.toggle_float_all()
    local workspace = hl.get_active_workspace()
    if not workspace then
        return
    end
    local enable = not float_all[workspace.id]
    float_all[workspace.id] = enable or nil
    for _, window in ipairs(hl.get_workspace_windows(workspace.id)) do
        hl.dispatch(hl.dsp.window.float({ window = window, action = enable and "enable" or "disable" }))
    end
end

--- Para `hl.on("window.open", …)`: flotar las ventanas nuevas de un workspace en modo «todo flotante».
---@param window HL.Window
function windows.float_on_open(window)
    local workspace = window.workspace
    if workspace and float_all[workspace.id] then
        hl.dispatch(hl.dsp.window.float({ window = window, action = "enable" }))
    end
end

return windows
