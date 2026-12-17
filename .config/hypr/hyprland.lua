-- Hyprland: punto de entrada. Solo carga los módulos, en orden; no configura nada por sí mismo.
--
--   config/       una sección de la configuración por archivo (se aplica al cargarse)
--   lib/          lógica que usan los atajos (cada módulo devuelve una tabla de funciones)
--   hosts/        datos por máquina: monitores y roles (tablas puras); se elige por hostname
--   colors.lua    paleta de Matugen para Hyprland (generado, no se versiona)
--   scripts/      shell que sigue siendo shell (bloqueo, wallpaper, barra…)
--
-- hyprlock.conf, hypridle.conf y weather.conf siguen en hyprlang: son de otros programas.
-- Cada `require` aísla los errores de su módulo: si uno falla, el resto de la configuración se aplica igual.

require("config.env")
require("config.monitors") -- antes que los atajos: define los roles de monitor
require("config.input")
require("config.look")
require("config.animations")
require("config.misc")
require("config.rules")
require("config.binds")
require("config.autostart")
