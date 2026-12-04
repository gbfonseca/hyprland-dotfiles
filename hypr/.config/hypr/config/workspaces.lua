-- Workspaces per Monitor
-- 1..5 -> Primary monitor (DP-3)
-- 6..10 -> Secondary monitor (HDMI-A-1)

for i = 1, 5 do
    hl.workspace_rule({
        workspace  = tostring(i),
        monitor    = MONITOR1,
        default    = (i == 1),
        persistent = (i <= 3),
    })
end

for i = 6, 10 do
    hl.workspace_rule({
        workspace  = tostring(i),
        monitor    = MONITOR2,
        default    = (i == 6),
        persistent = (i == 6),
    })
end

hl.workspace_rule({
    workspace = "name:gaming",
    monitor   = PRIMARY_MONITOR,
})
