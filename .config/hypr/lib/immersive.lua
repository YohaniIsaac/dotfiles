--- Modo inmersivo por workspace (Super+Shift+F): sin gaps, sombras, esquinas redondeadas ni barra, de modo que las
--- ventanas en mosaico ocupan el monitor entero. Conserva un borde finísimo (BORDER_PX; 0 = ninguno) solo para ver
--- cuál tiene el foco: lo pintan las reglas «immersive-frame-*» de config/rules.lua a las ventanas con la etiqueta
--- `immersive`. Siguen siendo mosaico normal (se pueden redimensionar, mover y cerrar). Reemplaza a
--- toggle-immersive.sh.
---
--- Cómo funciona (todo medido en el 0.57.2):
---  · Una regla de workspace (gaps 0, grosor del borde, sin esquinas ni sombra). Se FUSIONA con la estática de
---    config/monitors.lua (el monitor y el `default` se conservan). No reacomoda las ventanas ya abiertas.
---  · La etiqueta `immersive` en cada ventana del workspace: poner o quitar una etiqueta hace que Hyprland
---    reevalúe esa ventana (grosor, redondeo y sombra de la regla de workspace incluidos) y recalcule el layout;
---    poner una que ya tiene no reevalúa nada, por eso se quita y se pone.
---  · El borde se reserva igual en todas las ventanas aunque no tengan el foco (negro, no ausente): quitárselo solo
---    a las demás las redimensionaría en cada cambio de foco y las terminales redibujarían sus TUI.
---  · Recargar la configuración borra las reglas dinámicas: `reapply` las rehace con el evento config.reloaded.
---    Las etiquetas sobreviven a una recarga.
---  · Las ventanas que se abren o llegan a un workspace inmersivo toman la etiqueta solas (antes faltaba el color
---    por foco hasta la próxima pulsación).
---  · Estado: ids de workspace en $XDG_RUNTIME_DIR/hypr-immersive-lua (o en $HYPR_IMMERSIVE_STATE: así las pruebas en
---    un Hyprland anidado no pisan el de la sesión real). No es el archivo del script, `hypr-immersive`: mientras
---    la sesión en marcha use el script, los dos no se pisan. La barra de AGS se oculta con
---    `ags request immersive <ids>`.

local immersive = {}

local BORDER_PX = 1
local TAG = "immersive"
local STATE_PATH = os.getenv("HYPR_IMMERSIVE_STATE") or ((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-immersive-lua")

--- Workspaces en modo inmersivo.
---@type table<integer, true>
local active = {}

---@return integer[]
local function sorted_ids()
    local ids = {}
    for id in pairs(active) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    return ids
end

local function load_state()
    local file = io.open(STATE_PATH, "r")
    if not file then
        return
    end
    for line in file:lines() do
        local id = tonumber(line)
        if id then
            active[math.tointeger(id) or id] = true
        end
    end
    file:close()
end

local function save_state()
    local file = io.open(STATE_PATH, "w")
    if not file then
        return
    end
    for _, id in ipairs(sorted_ids()) do
        file:write(id, "\n")
    end
    file:close()
end

local function sync_bar()
    hl.exec_cmd("ags request immersive " .. table.concat(sorted_ids(), " "))
end

---@param window HL.Window
---@param change "+"|"-"
local function tag(window, change)
    hl.dispatch(hl.dsp.window.tag({ window = window, tag = change .. TAG }))
end

--- Poner la etiqueta a una ventana que ya la tiene no reevalúa nada: se quita y se pone.
---@param window HL.Window
local function retag(window)
    tag(window, "-")
    tag(window, "+")
end

---@param id integer
local function enter(id)
    hl.workspace_rule({
        workspace = tostring(id),
        gaps_in = 0,
        gaps_out = 0,
        border_size = BORDER_PX,
        no_border = BORDER_PX == 0,
        no_rounding = true,
        no_shadow = true,
    })
    -- La regla de workspace se aplica al final del evento; las etiquetas reevalúan ya (ver «Prop Refresh» en la wiki).
    hl.exec_scheduled_prop_refresh_immediately()
    for _, window in ipairs(hl.get_workspace_windows(id)) do
        retag(window)
    end
end

--- Devolver el workspace a los valores de la configuración (la regla fusionada necesita valores explícitos).
---@param id integer
local function leave(id)
    local border_size = hl.get_config("general.border_size")
    hl.workspace_rule({
        workspace = tostring(id),
        gaps_in = hl.get_config("general.gaps_in"),
        gaps_out = hl.get_config("general.gaps_out"),
        border_size = border_size,
        no_border = border_size == 0,
        no_rounding = false,
        no_shadow = false,
    })
    hl.exec_scheduled_prop_refresh_immediately()
    for _, window in ipairs(hl.get_workspace_windows(id)) do
        tag(window, "-")
    end
end

--- Alterna el modo en un workspace (por defecto, el activo).
---@param id? integer
function immersive.toggle(id)
    if not id then
        local workspace = hl.get_active_workspace()
        id = workspace and workspace.id
        if not id then
            return
        end
    end

    local message
    if active[id] then
        active[id] = nil
        leave(id)
        message = "Desactivado"
    else
        active[id] = true
        enter(id)
        message = "Activado"
    end
    save_state()
    sync_bar()
    hl.exec_cmd(("notify-send -t 1500 'Modo inmersivo' '%s (workspace %d)'"):format(message, id))
end

--- Rehace las reglas de workspace de todos los workspaces en el modo (hace falta tras recargar Hyprland).
function immersive.reapply()
    local ids = sorted_ids()
    for _, id in ipairs(ids) do
        enter(id)
    end
    if #ids > 0 then
        sync_bar()
    end
end

--- Para `hl.on("window.open", …)`.
---@param window HL.Window
function immersive.on_open(window)
    if window.workspace and active[window.workspace.id] then
        tag(window, "+")
    end
end

--- Para `hl.on("window.move_to_workspace", …)`: la etiqueta va con el workspace, no con la ventana.
---@param window HL.Window
---@param workspace HL.Workspace
function immersive.on_move(window, workspace)
    tag(window, workspace and active[workspace.id] and "+" or "-")
end

load_state()

return immersive
