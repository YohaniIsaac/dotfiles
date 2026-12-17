--- Ajustes de pantalla que se cambian al vuelo con un atajo.

local display = {}

-- Límites de cursor.zoom_factor (con más de 10 Hyprland da error de configuración).
local ZOOM_MIN = 1
local ZOOM_MAX = 10

--- Acercar o alejar la pantalla alrededor del cursor.
---@param delta number
---@return fun()
function display.zoom_by(delta)
    return function()
        local current = hl.get_config("cursor.zoom_factor") or ZOOM_MIN
        local target = math.min(ZOOM_MAX, math.max(ZOOM_MIN, current + delta))
        hl.config({ cursor = { zoom_factor = target } })
    end
end

function display.reset_zoom()
    hl.config({ cursor = { zoom_factor = ZOOM_MIN } })
end

--- Activar o desactivar las animaciones (vuelven a su valor al recargar la configuración).
function display.toggle_animations()
    local enabled = not hl.get_config("animations.enabled")
    hl.config({ animations = { enabled = enabled } })
    hl.exec_cmd(("notify-send -t 1500 'Animaciones' '%s'"):format(enabled and "Activadas" or "Desactivadas"))
end

return display
