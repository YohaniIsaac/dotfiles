--- @sync entry
-- Enter inteligente: sobre una carpeta ENTRA en ella (nunca la abre con el editor); sobre un archivo
-- hace lo de siempre (`open`: nvim para texto, image-open para imágenes, etc.).
-- Sin esto, en yazi 26.9 la regla por defecto de las carpetas empieza por `edit` y Enter lanzaba
-- `nvim <carpeta>`. Basado en el plugin oficial yazi-rs/plugins:smart-enter, sin dependencias.
return {
	entry = function()
		local h = cx.active.current.hovered
		ya.emit(h and h.cha.is_dir and "enter" or "open", {})
	end,
}
