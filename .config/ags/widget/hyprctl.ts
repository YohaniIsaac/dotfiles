import { execAsync } from "ags/process"

// Órdenes de la barra al compositor. Con la configuración en Lua, `hyprctl dispatch` recibe una expresión Lua y la
// lógica de workspaces vive en ~/.config/hypr/lib/ (se llama con `hyprctl eval`).

const run = (args: string[]) => execAsync(args).catch(() => {})

/** Ir al workspace `id` (el monitor que lo tiene toma el foco). */
export function focusWorkspace(id: number) {
  return run(["hyprctl", "dispatch", `hl.dsp.focus({ workspace = ${id} })`])
}

/** Workspace siguiente (+1) o anterior (-1) del bloque del monitor activo: la rueda sobre los puntos de workspace. */
export function cycleWorkspace(step: 1 | -1) {
  return run(["hyprctl", "eval", `require("lib.workspaces").cycle(${step})()`])
}

/**
 * Lanza un programa como hijo del compositor y no de la barra: así sobrevive si la barra se reinicia (y, con la
 * sesión bloqueada, el stdout de hyprlock no es un pipe nuestro: al cerrarse mataría a hyprlock por SIGPIPE).
 */
export function execInCompositor(command: string) {
  return run(["hyprctl", "dispatch", `hl.dsp.exec_cmd([==[${command}]==])`])
}
