-- Curvas de Bézier: nombre → los dos puntos de control.
local CURVES = {
    easeOutQuint = { { 0.23, 1 }, { 0.32, 1 } },
    linear = { { 0, 0 }, { 1, 1 } },
    almostLinear = { { 0.5, 0.5 }, { 0.75, 1 } },
    quick = { { 0.15, 0 }, { 0.1, 1 } },
}

-- leaf = qué se anima (árbol de animaciones en la wiki), speed = décimas de segundo.
-- Lo que no está aquí hereda de su padre (p. ej. windowsMove hereda de windows).
local ANIMATIONS = {
    { leaf = "global", speed = 10, bezier = "default" },
    { leaf = "border", speed = 5.39, bezier = "easeOutQuint" },
    { leaf = "windows", speed = 4.79, bezier = "easeOutQuint" },
    { leaf = "windowsIn", speed = 4.1, bezier = "easeOutQuint", style = "popin 87%" },
    { leaf = "windowsOut", speed = 1.49, bezier = "linear", style = "popin 87%" },
    { leaf = "fadeIn", speed = 1.73, bezier = "almostLinear" },
    { leaf = "fadeOut", speed = 1.46, bezier = "almostLinear" },
    { leaf = "fade", speed = 3.03, bezier = "quick" },
    { leaf = "layers", speed = 3.81, bezier = "easeOutQuint" },
    { leaf = "layersIn", speed = 4, bezier = "easeOutQuint", style = "fade" },
    { leaf = "layersOut", speed = 1.5, bezier = "linear", style = "fade" },
    { leaf = "fadeLayersIn", speed = 1.79, bezier = "almostLinear" },
    { leaf = "fadeLayersOut", speed = 1.39, bezier = "almostLinear" },
    { leaf = "workspaces", speed = 1.94, bezier = "almostLinear", style = "fade" },
    { leaf = "workspacesIn", speed = 1.21, bezier = "almostLinear", style = "fade" },
    { leaf = "workspacesOut", speed = 1.94, bezier = "almostLinear", style = "fade" },
    { leaf = "zoomFactor", speed = 7, bezier = "quick" },
}

hl.config({ animations = { enabled = true } })

for name, points in pairs(CURVES) do
    hl.curve(name, { type = "bezier", points = points })
end

for _, animation in ipairs(ANIMATIONS) do
    animation.enabled = true
    hl.animation(animation)
end
