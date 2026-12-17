-- Monitores de esta máquina y sus bloques de workspaces. Los datos salen de hosts/<máquina>.lua.
local host = require("lib.host")
local workspaces = require("lib.workspaces")

local profile = host.profile()

for _, monitor in ipairs(profile.monitors) do
    hl.monitor(monitor)
end

-- Cada rol tiene su bloque de workspaces fijos a su monitor; el primero de cada bloque es el que se ve
-- al arrancar. La barra de AGS lee estas reglas (`hyprctl workspacerules -j`) para saber el rango de
-- cada monitor, así que los roles que no existen en esta máquina simplemente no tienen reglas.
for role, output in ipairs(profile.roles) do
    local first, last = workspaces.block(role)
    for id = first, last do
        hl.workspace_rule({ workspace = tostring(id), monitor = output, default = id == first })
    end
end
