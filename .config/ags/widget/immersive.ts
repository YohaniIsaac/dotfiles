import app from "ags/gtk4/app"
import Hyprland from "gi://AstalHyprland"

// Modo inmersivo por workspace (`ags request immersive 3 7`): en los workspaces de la lista la barra se
// oculta (una ventana de capa oculta no tiene superficie, así que suelta su zona exclusiva y las ventanas
// en mosaico ocupan la pantalla entera). Cada monitor muestra u oculta SU barra según cuál sea su workspace
// activo, de modo que cambiar de workspace (o mover uno a otro monitor) la devuelve o la quita sola.
//
// Los gaps, el borde y el redondeo los pone `~/.config/hypr/scripts/toggle-immersive.sh` con reglas de
// workspace; este módulo solo se ocupa de la barra. La lista vive aquí en memoria: si AGS se reinicia, las
// barras vuelven a verse hasta que el script vuelva a enviar la lista (la siguiente vez que se pulse el atajo).

const hypr = Hyprland.get_default()
let ids = new Set<number>()

function sync() {
  if (!hypr) return
  for (const mon of hypr.monitors) {
    const bar = app.get_windows().find(w => w.name === `bar-${mon.name}`)
    const wsId = mon.active_workspace?.id
    bar?.set_visible(!(wsId !== undefined && ids.has(wsId)))
  }
}

hypr?.connect("notify::focused-workspace", sync)
hypr?.connect("notify::monitors", sync)
hypr?.connect("event", (_h: unknown, name: string) => {
  if (name === "workspacev2" || name === "moveworkspacev2" || name === "focusedmonv2") sync()
})

export function setImmersive(list: string[]): string {
  ids = new Set(list.map(Number).filter(n => Number.isInteger(n)))
  sync()
  return `inmersivo: ${[...ids].join(" ") || "ninguno"}`
}
