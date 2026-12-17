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

-- Yazi ---------------------------------------------------------------------------------------------

local YAZI_CLASS = "yazi-popup"
local YAZI_KEPT_TAG = "yazi-kept"

-- Un `exec` de Hyprland NO hereda lo que exporta .zshrc: sin esto yazi intentaba abrir con `vi` (no está) y
-- fallaba con cualquier archivo, y no encontraba `image-open` (vive en ~/.local/bin). Mismos valores que
-- EDITOR/VISUAL/PATH de ~/.zshrc: si cambian allí, cambiarlos aquí. No se usa `zsh -ic`: tarda ~0,5 s.
local YAZI_COMMAND = 'env EDITOR="${EDITOR:-nvim}" VISUAL="${VISUAL:-nvim}" PATH="$HOME/.local/bin:$PATH" '
    .. "kitty --class " .. YAZI_CLASS .. " -e yazi"

---@param window HL.Window
---@param name string
---@return boolean
local function has_tag(window, name)
    local tags = window.tags
    if type(tags) == "string" then
        return tags == name
    end
    for _, tag in ipairs(tags or {}) do
        if tag == name then
            return true
        end
    end
    return false
end

--- Super+Y: yazi como popup y, con una segunda pulsación, como ventana fija del workspace. Reemplaza a
--- yazi-popup.sh.
---  · 1.ª pulsación: abre yazi en una ventana flotante y centrada (la regla `yazi-popup` de config/rules.lua le
---    da el tamaño y la posición).
---  · 2.ª, con el popup abierto en este workspace: lo CONSERVA. Lo pasa a mosaico, con un lugar propio entre las
---    demás ventanas, y le pone la etiqueta `yazi-kept` para que deje de contar como popup temporal.
---  · 3.ª: como el anterior ya no es un popup, abre uno nuevo.
function windows.yazi_popup()
    local workspace = hl.get_active_workspace()
    for _, window in ipairs(workspace and hl.get_workspace_windows(workspace.id) or {}) do
        if window.class == YAZI_CLASS and window.floating and not has_tag(window, YAZI_KEPT_TAG) then
            hl.dispatch(hl.dsp.window.tag({ window = window, tag = "+" .. YAZI_KEPT_TAG }))
            hl.dispatch(hl.dsp.window.float({ window = window, action = "disable" }))
            hl.dispatch(hl.dsp.focus({ window = window }))
            return
        end
    end
    hl.exec_cmd(YAZI_COMMAND)
end

return windows
