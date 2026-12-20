-- Atajos de teclado. Cada uno lleva una descripción "Sección: texto": es lo que muestra `Super + /`
-- (scripts/binds-list.sh la lee del compositor con `hyprctl binds -j`).
local display = require("lib.display")
local immersive = require("lib.immersive")
local windows = require("lib.windows")
local workspaces = require("lib.workspaces")

local TERMINAL = "kitty"
-- El comando de Brave depende del paquete: `brave-bin` (AUR) instala `brave`, el repositorio oficial de Brave
-- `brave-browser`. Se lanza el que exista (con el nombre fijo, el atajo fallaba en silencio: aquí solo hay `brave`).
local BROWSER = "if command -v brave >/dev/null; then exec brave; else exec brave-browser; fi"
local SCRIPTS = "~/.config/hypr/scripts/"
local SHOT_DIR = "~/Pictures/Screenshots"
local SHOT_FILE = SHOT_DIR .. "/$(date +'%Y%m%d_%H%M%S').png"

local dsp = hl.dsp
local exec = dsp.exec_cmd

--- "SHIFT + Q" → "SUPER + SHIFT + Q"
---@param combo string
---@return string
local function mod(combo)
    return "SUPER + " .. combo
end

--- Registrador de atajos de una sección.
---@param name string
---@return fun(keys: string, action: HL.Dispatcher|function, text: string, flags?: HL.BindOptions)
local function section(name)
    return function(keys, action, text, flags)
        local options = { description = name .. ": " .. text }
        for flag, value in pairs(flags or {}) do
            options[flag] = value
        end
        hl.bind(keys, action, options)
    end
end

--- Captura con grim a ~/Pictures/Screenshots/ (la carpeta se crea si falta).
---@param grim_args string
local function screenshot(grim_args)
    return exec(("mkdir -p %s && grim %s%s"):format(SHOT_DIR, grim_args, SHOT_FILE))
end

-- Aplicaciones ------------------------------------------------------------------------------------

local apps = section("Aplicaciones")

apps(mod("Return"), exec(TERMINAL), "Terminal (kitty)")
apps(mod("B"), exec(BROWSER), "Navegador (Brave)")
apps(mod("Y"), windows.yazi_popup, "Yazi en popup; pulsar otra vez lo conserva en el workspace")
apps(
    mod("D"),
    exec("pkill rofi || rofi -show drun -theme ~/.config/rofi/config.rasi -modi drun,filebrowser,run,window"),
    "Lanzador (Rofi)"
)
apps(mod("W"), exec(SCRIPTS .. "wallpaperSelect.sh"), "Selector de wallpaper y colores")
apps(mod("V"), exec("cliphist list | rofi -dmenu | cliphist decode | wl-copy"), "Historial del portapapeles")
apps(mod("slash"), exec(SCRIPTS .. "binds-list.sh"), "Lista de atajos")

-- Ventanas ----------------------------------------------------------------------------------------

local win = section("Ventanas")

win(mod("Q"), dsp.window.close(), "Cerrar")
win(mod("SHIFT + Q"), dsp.window.signal({ signal = 15 }), "Terminar el proceso (SIGTERM)")
win(mod("F"), dsp.window.fullscreen({ mode = "fullscreen" }), "Pantalla completa")
win(mod("M"), dsp.window.fullscreen({ mode = "maximized" }), "Maximizar (conserva la barra)")
win(mod("SHIFT + F"), function()
    immersive.toggle()
end, "Modo inmersivo: sin gaps, bordes ni barra")
win(mod("T"), dsp.window.float({ action = "toggle" }), "Alternar flotante")
win(mod("SHIFT + T"), windows.toggle_float_all, "Todo el workspace flotante (alternar)")
win(mod("SHIFT + J"), dsp.layout("togglesplit"), "Cambiar la orientación del split")
win(mod("SHIFT + K"), dsp.layout("swapsplit"), "Intercambiar el split")

win("ALT + Tab", function()
    hl.dispatch(dsp.window.cycle_next())
    hl.dispatch(dsp.window.alter_zorder({ mode = "top" }))
end, "Siguiente ventana", { repeating = true })

win(mod("mouse:272"), dsp.window.drag(), "Mover arrastrando", { mouse = true })
win(mod("mouse:273"), dsp.window.resize(), "Redimensionar arrastrando", { mouse = true })

-- Teclas h/j/k/l (como en vim): mover el foco, intercambiar ventanas y redimensionar.
local DIRECTIONS = {
    { key = "h", name = "left", label = "la izquierda", dx = -1, dy = 0 },
    { key = "l", name = "right", label = "la derecha", dx = 1, dy = 0 },
    { key = "k", name = "up", label = "arriba", dx = 0, dy = -1 },
    { key = "j", name = "down", label = "abajo", dx = 0, dy = 1 },
}
local RESIZE_STEP = 40

for _, direction in ipairs(DIRECTIONS) do
    win(
        mod(direction.key),
        windows.focus_within_monitor(direction.name),
        "Foco hacia " .. direction.label .. " (sin salir del monitor)"
    )
    win(
        mod("ALT + " .. direction.key),
        dsp.window.swap({ direction = direction.name }),
        "Intercambiar con la ventana de " .. direction.label
    )
    win(
        mod("CTRL + " .. direction.key),
        dsp.window.resize({ x = direction.dx * RESIZE_STEP, y = direction.dy * RESIZE_STEP, relative = true }),
        "Redimensionar hacia " .. direction.label,
        { repeating = true }
    )
end

-- Workspaces y monitores --------------------------------------------------------------------------

local ws = section("Workspaces")

-- Super + 1…0 va al N-ésimo workspace del monitor activo (cada monitor tiene su bloque; lib/workspaces.lua).
for n = 1, workspaces.PER_MONITOR do
    local key = tostring(n % 10) -- la tecla 0 es el workspace 10
    ws(mod(key), workspaces.focus(n), ("Ir al workspace %d del monitor activo"):format(n))
    ws(
        mod("SHIFT + " .. key),
        workspaces.move_window(n),
        ("Mover la ventana al workspace %d del monitor activo"):format(n)
    )
end

-- F1/F2/F3 = monitor del rol 1/2/3 de hosts/<máquina>.lua
for role = 1, 3 do
    ws(mod("F" .. role), workspaces.focus_monitor(role), ("Enfocar el monitor %d"):format(role))
    ws(
        mod("SHIFT + F" .. role),
        workspaces.send_window_to_monitor(role),
        ("Mover la ventana al monitor %d"):format(role)
    )
end

ws(mod("Tab"), workspaces.toggle_main_monitors(), "Alternar el foco entre los dos monitores principales")
ws(mod("CTRL + W"), workspaces.repair, "Reparar workspaces (si quedaron en el monitor equivocado)")

-- Sistema -----------------------------------------------------------------------------------------

local sys = section("Sistema")

sys(mod("SHIFT + L"), exec(SCRIPTS .. "lock.sh"), "Bloquear la pantalla")
sys(mod("CTRL + Q"), exec("wlogout"), "Menú de salida")
sys(mod("CTRL + R"), dsp.reload_config(), "Recargar Hyprland")
sys(mod("SHIFT + A"), display.toggle_animations, "Activar o desactivar las animaciones")
sys("Print", screenshot(""), "Captura de pantalla completa")
sys(mod("Print"), screenshot('-g "$(slurp)" '), "Captura de una región")
sys(mod("SHIFT + mouse_down"), display.zoom_by(0.5), "Acercar la pantalla")
sys(mod("SHIFT + mouse_up"), display.zoom_by(-0.5), "Alejar la pantalla")
sys(mod("SHIFT + Z"), display.reset_zoom, "Restablecer el zoom")

-- Multimedia (funcionan también con la pantalla bloqueada) -------------------------------------------

local media = section("Multimedia")

local LOCKED = { locked = true }
local LOCKED_REPEATING = { locked = true, repeating = true }

media(
    "XF86AudioRaiseVolume",
    exec("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    "Subir el volumen",
    LOCKED_REPEATING
)
media("XF86AudioLowerVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), "Bajar el volumen", LOCKED_REPEATING)
media("XF86AudioMute", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), "Silenciar el audio", LOCKED_REPEATING)
media(
    "XF86AudioMicMute",
    exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    "Silenciar el micrófono",
    LOCKED_REPEATING
)
media("XF86MonBrightnessUp", exec("brightnessctl -e4 -n2 set 5%+"), "Subir el brillo", LOCKED_REPEATING)
media("XF86MonBrightnessDown", exec("brightnessctl -e4 -n2 set 5%-"), "Bajar el brillo", LOCKED_REPEATING)

-- Spotify tiene prioridad sobre cualquier otro reproductor
media("XF86AudioNext", exec("playerctl -p spotify,%any next"), "Pista siguiente", LOCKED)
media("XF86AudioPause", exec("playerctl -p spotify,%any play-pause"), "Pausar o reanudar", LOCKED)
media("XF86AudioPlay", exec("playerctl -p spotify,%any play-pause"), "Reproducir o pausar", LOCKED)
media("XF86AudioPrev", exec("playerctl -p spotify,%any previous"), "Pista anterior", LOCKED)
