import app from "ags/gtk4/app"
import { Gdk, Gtk } from "ags/gtk4"
import { For, createState, onCleanup } from "ags"
import GLib from "gi://GLib"
import style from "./style.scss"

import MediaPlayer from "./widget/MediaPlayer"
import AudioPopup  from "./widget/AudioPopup"
import NetworkPopup from "./widget/NetworkPopup"
import BottomBar   from "./widget/bars/BottomBar"
import PopupBackdrop from "./widget/PopupBackdrop"
import { openPopup } from "./widget/Popup"
import { setImmersive, syncImmersive } from "./widget/immersive"
import Hyprland from "gi://AstalHyprland"

// ── Una barra por monitor, siguiendo los monitores que hay ─────────────────────────────────────────
// Al iniciar sesión, o al conectar o desconectar una pantalla, el monitor se reinicializa y llega a desconectarse y
// volver (el HDMI del KTC lo hace al arrancar y en cada cambio de señal). Si las barras se crean solo al arrancar,
// la del monitor que se fue se re-mapea en el que queda (dos barras apiladas) y el que vuelve se queda sin barra.
//
// Aquí la lista de monitores es un estado: cada monitor con nombre de conector tiene su barra y su fondo de
// popups, que nacen y mueren con él (`For` los destruye y suelta sus suscripciones y sondeos, así no se acumulan
// al enchufar y desenchufar). Lo que se fue se quita al instante; lo nuevo espera SETTLE_MS a que el monitor se
// asiente (el conector tarda en llegar y un monitor que parpadea no debe crear y destruir barras sin parar).

const SETTLE_MS = 1000
const MAX_WAITS = 10   // cuántas veces se vuelve a esperar a un monitor cuyo conector aún no llegó

const hypr = Hyprland.get_default()

// Un monitor está listo si sigue conectado y ya se sabe su conector: la barra se llama `bar-<conector>`, y sin
// conector todas se llamarían igual y mostrarían los workspaces 1-10.
const ready = (m: Gdk.Monitor) => m.is_valid() && !!m.get_connector()

const [monitors, setMonitors] = createState<Gdk.Monitor[]>([])

let timer = 0
let waits = 0

function reconcile() {
  timer = 0
  const all = app.get_monitors().filter(m => m.is_valid())
  const now = all.filter(ready)
  const prev = monitors.peek()
  if (now.length !== prev.length || !now.every(m => prev.includes(m))) setMonitors(now)
  // Un monitor sin conector todavía: se mira otra vez en un momento.
  if (all.length > now.length && ++waits <= MAX_WAITS) schedule()
}

function schedule() {
  // Lo que ya no está se quita en el acto: su barra no debe quedar suelta en otro monitor mientras se espera.
  const live = app.get_monitors().filter(m => m.is_valid())
  const prev = monitors.peek()
  const kept = prev.filter(m => live.includes(m))
  if (kept.length !== prev.length) setMonitors(kept)

  if (timer) GLib.source_remove(timer)
  timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, SETTLE_MS, () => { reconcile(); return GLib.SOURCE_REMOVE })
}

function onMonitorsChanged() {
  waits = 0
  schedule()
}

// Barra y fondo de popups de un monitor. Se crean dentro del ámbito de su elemento en `For`: lo que se registre
// con onCleanup se suelta cuando el monitor se va.
function MonitorShell(monitor: Gdk.Monitor) {
  const backdrop = PopupBackdrop(monitor) as unknown as Gtk.Window
  onCleanup(() => backdrop.destroy())
  const bar = BottomBar(monitor) as unknown as Gtk.Window
  // Una barra nueva aparece visible: si el workspace de su monitor está en modo inmersivo, hay que ocultarla.
  GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => { syncImmersive(); return GLib.SOURCE_REMOVE })
  return bar
}

let shells: unknown   // la lista de barras debe vivir tanto como la aplicación

app.start({
  // Otra instancia para probar la barra en un compositor anidado sin tocar la real (AGS_INSTANCE=nombre).
  instanceName: GLib.getenv("AGS_INSTANCE") ?? undefined,
  css: style,
  // `ags request popup <media-popup|audio-popup|network-popup> [monitor]`: abre (o cierra) el popup
  // colgando de su píldora, como el clic. Sin monitor, el que tiene el foco.
  requestHandler(argv: string[], response: (r: string) => void) {
    if (argv[0] === "popup" && argv[1]) {
      const connector = argv[2] ?? Hyprland.get_default()?.focused_monitor?.name
      return response(openPopup(argv[1], connector))
    }
    // `ags request immersive [id…]`: workspaces (ids) en los que la barra se oculta; sin ids, ninguno.
    if (argv[0] === "immersive") return response(setImmersive(argv.slice(1)))
    // `ags request bars`: rehace las barras desde cero, una por monitor (por si algo quedó mal puesto).
    if (argv[0] === "bars") {
      setMonitors([])
      waits = 0
      reconcile()
      return response(`barras: ${monitors.peek().map(m => m.get_connector()).join(" ") || "ninguna"}`)
    }
    response("uso: ags request popup <nombre> [monitor] | immersive [id…] | bars")
  },
  main() {
    MediaPlayer()
    AudioPopup()
    NetworkPopup()

    setMonitors(app.get_monitors().filter(ready))
    shells = For({
      each: monitors,
      cleanup: (win) => (win as unknown as Gtk.Window).destroy(),
      children: (monitor: Gdk.Monitor) => MonitorShell(monitor),
    })

    // Cualquier cambio de monitores, visto por GTK o por Hyprland, vuelve a poner las barras en orden.
    app.connect("notify::monitors", onMonitorsChanged)
    hypr?.connect("monitor-added", onMonitorsChanged)
    hypr?.connect("monitor-removed", onMonitorsChanged)

    // Red de seguridad al arrancar: la pantalla puede reinicializarse unos segundos después del inicio de sesión.
    for (const ms of [2500, 6000]) {
      GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => { onMonitorsChanged(); return GLib.SOURCE_REMOVE })
    }
  },
})
