import { exec, execAsync } from "ags/process"
import GLib from "gi://GLib"

// Órdenes de la barra al compositor, para Hyprland con la configuración en Lua (0.57) y con hyprlang (0.56).
//
// Con config en Lua, `hyprctl dispatch` recibe una expresión Lua y la lógica de workspaces vive en
// ~/.config/hypr/lib/ (se llama con `hyprctl eval`). Con hyprlang, los despachadores clásicos y los scripts.
// Se detecta una sola vez al cargar (el compositor no cambia bajo una barra en marcha): `eval` solo existe con el
// gestor Lua; con hyprlang responde "eval is only supported with the lua config manager".
const lua = (() => {
  try { return exec(["hyprctl", "eval", "return 1"]).trim() === "ok" } catch { return false }
})()

const WS_NAV = `${GLib.get_home_dir()}/.config/hypr/scripts/workspace-nav.sh`

const run = (args: string[]) => execAsync(args).catch(() => {})

/** Ir al workspace `id` (el monitor que lo tiene toma el foco). */
export function focusWorkspace(id: number) {
  return lua
    ? run(["hyprctl", "dispatch", `hl.dsp.focus({ workspace = ${id} })`])
    : run(["hyprctl", "dispatch", "workspace", String(id)])
}

/** Workspace siguiente (+1) o anterior (-1) del bloque del monitor activo: la rueda sobre los puntos de workspace. */
export function cycleWorkspace(step: 1 | -1) {
  return lua
    ? run(["hyprctl", "eval", `require("lib.workspaces").cycle(${step})()`])
    : run(["bash", WS_NAV, step > 0 ? "next" : "prev"])
}

/**
 * Lanza un programa como hijo del compositor y no de la barra: así sobrevive si la barra se reinicia (y, con la
 * sesión bloqueada, el stdout de hyprlock no es un pipe nuestro: al cerrarse mataría a hyprlock por SIGPIPE).
 */
export function execInCompositor(command: string) {
  return lua
    ? run(["hyprctl", "dispatch", `hl.dsp.exec_cmd([==[${command}]==])`])
    : run(["hyprctl", "dispatch", "exec", command])
}
