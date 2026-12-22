-- yt-home — laptop de la casa + el KTC.
--
-- Disposición: la laptop a la izquierda y abajo, el KTC a la derecha y arriba. Se tocan SOLO por una esquina:
-- la esquina superior derecha de la laptop sobre la esquina inferior izquierda del KTC. Es a propósito (igual
-- que en yt-work): así el cursor no pasa de una pantalla a otra por accidente, solo por esa esquina; para
-- cambiar de monitor se usa Super+F1/F2. Para moverlos: x del KTC = ancho lógico de la laptop; y de la laptop
-- = alto lógico del KTC.
--
-- El KTC se identifica por EDID (`desc:`), no por puerto: así la posición y el modo no dependen del conector.
-- `desc:` debe coincidir con el INICIO de la descripción de `hyprctl monitors`.

---@type HostProfile
return {
    monitors = {
        -- Laptop (EDO LEN151WQXGA, 2560x1600@165): con escala 1.6 mide 1600x1000 px lógicos (2560/1.6 x 1600/1.6).
        -- Su esquina superior derecha queda en (1600, 1440): y = alto lógico del KTC.
        { output = "eDP-1", mode = "preferred", position = "0x1440", scale = 1.6 },
        -- KTC MGMG3240CQ: nativo 2560x1440 @ 144 Hz, a la derecha de la laptop y arriba. `cm = "srgb"`: siempre sRGB de
        -- 8 bits, sin pasar a HDR (ver `config` abajo).
        { output = "desc:Shenzhen KTC Technology Group MGMG3240CQ", mode = "2560x1440@144", position = "1600x0", scale = 1, cm = "srgb" },
        -- Cualquier otra pantalla: su modo preferido, a la derecha
        { output = "", mode = "preferred", position = "auto", scale = 1 },
    },

    -- Principal (el KTC, por HDMI) 1–10 y laptop 11–20. Los roles van por conector (las reglas de workspace y
    -- la barra los comparan con `hyprctl monitors`): si el KTC pasa a otro puerto, cambia el primero.
    -- Sin tercer rol: no hay un tercer monitor.
    roles = { "HDMI-A-1", "eDP-1" },

    -- Cursor por software: con escala fraccionaria y monitores de 144 y 165 Hz distintos, el cursor por
    -- hardware iba con lag (la laptop es híbrida: eDP-1 sale por la AMD y el HDMI del KTC por la NVIDIA).
    -- Si con Hyprland 0.57 ya no pasa, se borra este bloque.
    config = {
        cursor = { no_hardware_cursors = true },
        -- Sin cambio automático a HDR. El KTC se anuncia como HDR y el HDMI va por la NVIDIA a 2560x1440@144 (casi todo
        -- el ancho de banda de HDMI 2.0): al poner un video en pantalla completa Hyprland pasaba la salida a HDR (el
        -- kernel anotaba «nvidia-drm: Infoframe changed on CRTC 0 (hdr=1 colorspace=1)») y la pantalla se quedaba negra.
        render = { cm_auto_hdr = 0 },
    },
}
