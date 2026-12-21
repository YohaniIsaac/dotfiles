#!/usr/bin/env -S python3 -I
"""parity.py — ¿La configuración Lua reproduce a la hyprlang? Herramienta de la migración a 0.57.

Compara lo que hace el compositor VIVO (Hyprland 0.56 con los .conf) con un Hyprland 0.57 ANIDADO que carga el Lua
(lo levanta `check.sh parity`, o a mano con harness-up.sh y HARNESS_CONFIG=lua-config/hyprland.lua). Mira el valor
EFECTIVO, no el texto:

  1. opciones       las ~350 de `hyprctl descriptions` (`getoption` en los dos; el `current` de descriptions no sirve
                    en 0.56) — separa las fijadas por el .conf (deben ser iguales) de los valores por defecto que
                    cambiaron entre versiones (no los fijaba nadie: decisión tuya)
  2. atajos         teclas y banderas de keybindings.conf + custom.conf frente a `hyprctl binds -j` del anidado
  3. workspaces     `workspacerules -j` de los dos, por rol de monitor
  4. animaciones    hojas y curvas (`hyprctl animations`)
  5. el texto       env, exec-once y perfiles de monitores (hosts/*.conf frente a hosts/*.lua)

Se borra junto con los .conf cuando se haga el corte: sin ellos no hay con qué comparar.
Uso: parity.py <firma del anidado>   (el vivo es el de $HYPRLAND_INSTANCE_SIGNATURE). Sale con 1 si hay una diferencia
que importa.
"""
import json
import os
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

CONF = Path(os.environ.get("HYPR_CONFIG_DIR", Path.home() / ".config/hypr"))
HERE = Path(__file__).resolve().parent
REAL = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
NESTED = sys.argv[1] if len(sys.argv) > 1 else ""
if not REAL or not NESTED or REAL == NESTED:
    sys.exit("uso: parity.py <firma del Hyprland anidado> (dentro de la sesión real, que es la otra)")

bad = 0  # diferencias que importan


def hc(sig, *args):
    r = subprocess.run(["hyprctl", "--instance", sig, *args], capture_output=True, text=True, timeout=20)
    return r.stdout


def head(title):
    print(f"\n== {title} ==")


def report(ok, msg):
    global bad
    if not ok:
        bad += 1
    print(("  ✔ " if ok else "  ✘ ") + msg)


def squash(v):
    return re.sub(r"\s+", "", str(v))


# ------------------------------------------------------------------------------------------------ 1. opciones
def norm(raw):
    """(valor normalizado, fijada) de un `getoption -j`; el 0.56 usa int para los booleanos y custom para gradientes y gaps."""
    try:
        d = json.loads(raw)
    except ValueError:
        return None
    for k in ("int", "bool", "float", "str", "custom", "gradient", "css", "vec2", "choice"):
        if k in d:
            v = d[k]
            break
    else:
        return None
    if isinstance(v, (bool, int, float)):
        v = float(v)
    else:
        v = squash(v).lower()
        v = "" if v == "[[empty]]" else v  # así muestra el 0.57 una cadena vacía
    return v, d.get("set")


def conf_options(path):
    """Opciones `categoría:sub:clave` escritas en un .conf (sin los bloques de reglas ni las palabras clave)."""
    out, stack = {}, []
    for line in path.read_text().splitlines():
        s = line.split("#", 1)[0].strip()
        if not s:
            continue
        m = re.match(r"^([\w.]+)\s*\{$", s)
        if m:
            stack.append(m.group(1))
        elif s == "}":
            stack.pop()
        elif "=" in s and stack and stack[0] not in ("windowrule", "layerrule"):
            key, val = (x.strip() for x in s.split("=", 1))
            if key in ("bezier", "animation"):
                continue
            out[":".join(stack + [key])] = val
    return out


# Lo que el Lua deja fuera A PROPÓSITO aunque el .conf lo fijara: nombre → por qué. Todo lo demás tiene que ser igual.
INTENTIONAL = {
    "master:new_status": "el layout master no se usa (general:layout = dwindle ni hay atajos de master)",
}
# Perfiles cuya disposición de monitores en Lua ya no es la del .conf: nombre → por qué.
PERFILES_APARTE = {
    "yt-home": "hosts/yt-home.conf es la plantilla vieja; la laptop de la casa ya corre 0.57 y su disposición real, "
               "validada allí (pantalla externa por EDID, cursor por software), vive solo en hosts/yt-home.lua",
}

head("opciones efectivas (getoption en el 0.56 vivo y en el 0.57 con el Lua)")
names = [o["name"] for o in json.loads(hc(REAL, "descriptions", "-j"))]
same = fixed_same = 0
dropped, fixed_diff, default_diff, missing, intended = [], [], [], [], []
for name in names:
    a, b = norm(hc(REAL, "getoption", name, "-j")), norm(hc(NESTED, "getoption", name, "-j"))
    if a is None:
        continue
    (va, sa) = a
    if b is None:
        (missing if sa else []).append(name)  # que el 0.57 ya no la tenga solo importa si el .conf la fijaba
        continue
    (vb, sb) = b
    if va == vb:
        same += 1
        if sa and sb:
            fixed_same += 1
        elif sa and not sb:
            dropped.append(name)  # el .conf la fijaba y el Lua no: ya valía eso por defecto
    elif name in INTENTIONAL:
        intended.append((name, va, vb))
    elif sa:
        fixed_diff.append((name, va, vb))
    else:
        default_diff.append((name, va, vb))
print(f"  {len(names)} opciones; iguales: {same} (fijadas en los dos: {fixed_same}; fijadas solo en el .conf pero "
      f"ya eran el valor por defecto de 0.57: {len(dropped)})")
print(f"  ℹ el .conf las fijaba y el Lua no, con el mismo valor: {', '.join(n.split(':', 1)[1] for n in dropped)}")
report(not fixed_diff, f"opciones que fija el .conf y el Lua deja distintas: {len(fixed_diff)}")
for n, va, vb in fixed_diff:
    print(f"      {n}: 0.56 = {va} → 0.57 = {vb}")
for n, va, vb in intended:
    print(f"  ℹ a propósito: {n} (0.56 = {va} → 0.57 = {vb}): {INTENTIONAL[n]}")
report(not missing, f"opciones fijadas en el .conf que el 0.57 ya no tiene: {len(missing)}")
for n in missing:
    print(f"      {n}")
if default_diff:
    print(f"  ℹ {len(default_diff)} valores por DEFECTO distintos entre versiones (el .conf no los fijaba; el Lua tampoco):")
    for n, va, vb in default_diff:
        print(f"      {n}: 0.56 = {va} → 0.57 = {vb}")
known = set(names)
conf_opts = {}
for f in sorted(CONF.glob("*.conf")):
    if f.name not in ("hyprlock.conf", "hypridle.conf", "colors.conf", "weather.conf", "lock-font.conf"):
        conf_opts.update(conf_options(f))
unknown = sorted(set(conf_opts) - known)
report(not unknown, f"opciones escritas en los .conf: {len(conf_opts)}; sin descripción en el compositor: {len(unknown)}")
for n in unknown:
    print(f"      {n} = {conf_opts[n]}")

# ------------------------------------------------------------------------------------------------ 2. atajos
MASK = {"SHIFT": 1, "CAPS": 2, "CTRL": 4, "CONTROL": 4, "ALT": 8, "MOD2": 16, "MOD3": 32, "SUPER": 64, "WIN": 64,
        "LOGO": 64, "MOD4": 64, "MOD5": 128}


def conf_binds():
    out = Counter()
    for f in ("keybindings.conf", "custom.conf"):
        for line in (CONF / f).read_text().splitlines():
            m = re.match(r"^\s*(bind[a-z]*)\s*=\s*(.*)$", line)
            if not m:
                continue
            kw, rest = m.groups()
            mods, key = (x.strip() for x in rest.split(",", 2)[:2])
            mask = 0
            for tok in mods.replace("$mainMod", "SUPER").replace("_", " ").split():
                mask |= MASK[tok.upper()]
            fl = kw[4:]
            out[(mask, key.lower(), "l" in fl, "e" in fl, "m" in fl, "r" in fl, "n" in fl)] += 1
    return out


head("atajos (keybindings.conf + custom.conf frente a `binds -j` del 0.57)")
real = Counter()
for b in json.loads(hc(NESTED, "binds", "-j")):
    real[(b["modmask"], b["key"].lower(), b["locked"], b["repeat"], b["mouse"], b["release"], b["non_consuming"])] += 1
legacy = conf_binds()
# Dos atajos del .conf con la misma tecla (ALT+Tab: cyclenext y bringactivetotop) son UNO en Lua, con una función que
# hace las dos cosas; por eso se comparan las teclas, no el número de registros.
only_l, only_n = set(legacy) - set(real), set(real) - set(legacy)
report(not only_l and not only_n,
       f"{len(legacy)} teclas distintas en el .conf ({sum(legacy.values())} atajos), {len(real)} en Lua ({sum(real.values())}); "
       f"solo en el .conf: {len(only_l)}, solo en Lua: {len(only_n)}")
for t in only_l:
    print(f"      solo .conf: {t}")
for t in only_n:
    print(f"      solo Lua:   {t}")
merged = [t for t in legacy if legacy[t] != real.get(t)]
print(f"  ℹ teclas con varios atajos en el .conf que en Lua son uno solo: {merged}")
report(all(b["has_description"] for b in json.loads(hc(NESTED, "binds", "-j"))), "todos los atajos de Lua llevan descripción")

# ------------------------------------------------------------------------------------------------ 3. workspaces
head("reglas de workspace (por rol de monitor)")
host_conf = (CONF / "host.conf").resolve()
roles_legacy = []
for line in host_conf.read_text().splitlines():
    m = re.match(r"^\$mon(\d)\s*=\s*(\S+)", line)
    if m:
        roles_legacy.append(m.group(2))
nested_roles = {f"HEADLESS-{i}": i for i in (1, 2, 3)}  # hosts/nested.lua: tres salidas en este orden
rank = {o: i + 1 for i, o in enumerate(roles_legacy)}


def ws_rules(sig, roles):
    out = {}
    for r in json.loads(hc(sig, "workspacerules", "-j")):
        out[str(r.get("workspaceString", r.get("workspaceName")))] = (roles.get(r.get("monitor")), bool(r.get("default")))
    return out


a, b = ws_rules(REAL, rank), ws_rules(NESTED, nested_roles)
diff = {k: (a.get(k), b.get(k)) for k in set(a) | set(b) if a.get(k) != b.get(k)}
report(not diff and len(a) == len(b) > 0, f"{len(a)} reglas en el .conf y {len(b)} en Lua; distintas: {len(diff)}")
for k, v in sorted(diff.items(), key=lambda kv: int(kv[0]) if kv[0].isdigit() else 0)[:8]:
    print(f"      workspace {k}: .conf (rol, default) = {v[0]} · Lua = {v[1]}")

# ------------------------------------------------------------------------------------------------ 4. animaciones
head("animaciones y curvas")


def animations(sig):
    text = hc(sig, "animations")
    leaves = {}
    for block in text.split("\n\tname: ")[1:]:
        name = block.split("\n", 1)[0].strip()
        if "overridden: 1" not in block or "X0:" in block:
            continue
        leaves[name] = tuple(squash(re.search(rf"{k}: (.*)", block).group(1)) for k in ("bezier", "enabled", "speed", "style"))
    curves = {}
    for block in text.split("beziers:")[-1].split("\n\tname: ")[1:]:
        name = block.split("\n", 1)[0].strip()
        curves[name] = tuple(float(re.search(rf"{k}: (\S+)", block).group(1)) for k in ("X0", "Y0", "X1", "Y1"))
    return leaves, curves


(la, ca), (lb, cb) = animations(REAL), animations(NESTED)
conf_leaves = set()
for line in (CONF / "animation.conf").read_text().splitlines():
    m = re.match(r"^\s*animation\s*=\s*(\w+)", line)
    if m:
        conf_leaves.add(m.group(1))
diff = {n: (la.get(n), lb.get(n)) for n in conf_leaves if la.get(n) != lb.get(n)}
report(not diff, f"hojas fijadas en animation.conf: {len(conf_leaves)}; distintas en el 0.57: {len(diff)}")
for n, v in diff.items():
    print(f"      {n}: 0.56 = {v[0]} · 0.57 = {v[1]}")
extra = {n for n in set(la) | set(lb) if la.get(n) != lb.get(n)} - conf_leaves
if extra:
    print(f"  ℹ hojas que no fija el .conf y que difieren entre versiones: {sorted(extra)}")
used = {v[0] for v in lb.values()} | {v[0] for v in la.values()}
missing_curves = {n for n, c in ca.items() if n in used and cb.get(n) != c}
report(not missing_curves, f"curvas en uso iguales en las dos versiones (faltan o cambian: {sorted(missing_curves)})")

# ------------------------------------------------------------------------------------------------ 5. el texto


def dump(profile=None):
    env = dict(os.environ, HYPR_IMMERSIVE_STATE="/dev/null")
    if profile:
        env["HYPR_HOST"] = profile
    r = subprocess.run(["lua5.5", str(HERE / "mock_dump.lua"), str(CONF)], capture_output=True, text=True, env=env, timeout=60)
    return json.loads(r.stdout)


head("env y exec-once")
lua = dump("yt-work")
legacy_env = {}
for line in (CONF / "environment.conf").read_text().splitlines():
    m = re.match(r"^\s*env\s*=\s*([^,]+),(.*)$", line)
    if m:
        legacy_env[m.group(1).strip()] = m.group(2).strip()
removed = sorted(set(legacy_env) - set(lua["env"]))
changed = sorted(k for k in legacy_env if k in lua["env"] and lua["env"][k] != legacy_env[k])
added = sorted(set(lua["env"]) - set(legacy_env))
report(not changed and not added, f"env: {len(legacy_env)} en el .conf, {len(lua['env'])} en Lua; cambian: {changed}; nuevas: {added}")
print(f"  ℹ env que el Lua ya no fija (las pone SDDM/Hyprland): {removed}")
legacy_exec = []
for f in ("hyprland.conf", "autostart.conf"):
    for line in (CONF / f).read_text().splitlines():
        m = re.match(r"^\s*exec-once\s*=\s*(.*)$", line)
        if m:
            legacy_exec.append(m.group(1).strip())
only_conf = [c for c in legacy_exec if c not in lua["exec"]]
only_lua = [c for c in lua["exec"] if c not in legacy_exec]
print(f"  exec-once: {len(legacy_exec)} en el .conf, {len(lua['exec'])} en Lua")
print(f"  ℹ solo en el .conf: {only_conf}")
print(f"  ℹ solo en Lua: {only_lua}  (temporizadores: {len(lua['timers'])})")

head("perfiles de monitores (hosts/*.conf frente a hosts/*.lua)")
for conf in sorted((CONF / "hosts").glob("*.conf")):
    name = conf.stem
    mons, roles = [], []
    for line in conf.read_text().splitlines():
        m = re.match(r"^\s*monitor\s*=\s*(.*)$", line)
        if m:
            f = [x.strip() for x in m.group(1).split(",")]
            mons.append((f[0], f[1], f[2], f[3]))
        m = re.match(r"^\$mon(\d)\s*=\s*(\S+)", line)
        if m and m.group(2) != "none":
            roles.append(m.group(2))
    d = dump(name)

    def num(x):
        try:
            return float(x)
        except ValueError:
            return x

    lua_mons = [(m["output"], m["mode"], m["position"], str(m["scale"])) for m in d["monitors"]]
    ok_m = [(o, mo, p, num(s)) for o, mo, p, s in mons] == [(o, mo, p, num(s)) for o, mo, p, s in lua_mons]
    aparte = name in PERFILES_APARTE and not ok_m
    if aparte:
        # la disposición del .conf es la plantilla vieja: aquí solo se comparan los roles y los workspaces
        print(f"  ℹ {name}: monitores distintos a propósito: {PERFILES_APARTE[name]}")
        ok_m = True
    lua_roles = []
    for r in d["ws_rules"]:
        if r["monitor"] not in lua_roles:
            lua_roles.append(r["monitor"])
    ws_conf = {}
    for i, o in enumerate(roles):
        for k in range(10):
            ws_conf[str(i * 10 + k + 1)] = (o, k == 0)
    ws_lua = {r["workspace"]: (r["monitor"], bool(r.get("default"))) for r in d["ws_rules"]}
    report(ok_m and ws_conf == ws_lua, f"{name}: {len(mons)} monitores y {len(roles)} roles; "
           f"monitores {'aparte (ver arriba)' if aparte else 'iguales' if ok_m else 'DISTINTOS'}, "
           f"workspaces {'iguales' if ws_conf == ws_lua else 'DISTINTOS'}")
    if not ok_m:
        print(f"      .conf: {mons}\n      Lua:   {lua_mons}")

print(f"\n{'TODO IGUAL' if not bad else str(bad) + ' DIFERENCIA(S) QUE IMPORTAN'}")
sys.exit(1 if bad else 0)
