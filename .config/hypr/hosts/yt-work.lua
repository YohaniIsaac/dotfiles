-- yt-work — laptop del trabajo + 2 monitores.
--
-- Disposición en escalera, de izquierda a derecha: laptop → SAC LED MONITOR → ASUS VA27EHF. Cada monitor
-- toca al anterior SOLO por la esquina (su esquina superior izquierda queda sobre la inferior derecha del
-- anterior). Es a propósito: así el cursor no pasa de una pantalla a otra por accidente; para cambiar de
-- monitor se usa Super+F1/F2/F3. Para mover uno: x e y del siguiente = x+ancho, y+alto del anterior.
--
-- Los nombres de conector (DP-1, HDMI-A-1) cambian si se cambian los cables de entrada: tras moverlos,
-- comprueba con `hyprctl monitors` cuál es cuál (el modelo sale en "description") y ajusta este archivo.

---@type HostProfile
return {
    monitors = {
        -- Laptop: con escala 1.25 mide 1536x864 px lógicos (1920/1.25 x 1080/1.25); de ahí salen la x y la y del SAC.
        { output = "eDP-1", mode = "preferred", position = "0x0", scale = 1.25 },
        -- SAC LED MONITOR (máximo 75 Hz)
        { output = "HDMI-A-1", mode = "1920x1080@74.97", position = "1536x864", scale = 1 },
        -- ASUS VA27EHF (llega a 100 Hz)
        { output = "DP-1", mode = "1920x1080@100.05", position = "3456x1944", scale = 1 },
    },

    -- Un bloque de 10 workspaces por rol, en este orden (ver lib/workspaces.lua):
    -- principal (SAC) 1–10, ASUS 11–20, laptop 21–30. Super+F1/F2/F3 enfoca el monitor del rol 1/2/3.
    roles = { "HDMI-A-1", "DP-1", "eDP-1" },
}
