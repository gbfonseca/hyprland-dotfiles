-- Workspaces per Monitor
-- 1..5 -> primary monitor, 6..10 -> secondary monitor, resolved from the
-- outputs connected right now (MONITOR1, then MONITOR2, then left-to-right).

local function rankedMonitors()
    local priority = { [MONITOR1] = 1, [MONITOR2] = 2 }
    local list = hl.get_monitors() or {}
    table.sort(list, function(a, b)
        local pa, pb = priority[a.name] or 99, priority[b.name] or 99
        if pa ~= pb then return pa < pb end
        if a.x ~= b.x then return a.x < b.x end
        return a.y < b.y
    end)
    return list
end

local ranked = rankedMonitors()
local primary, secondary = MONITOR1, MONITOR2
-- At startup no output exists yet; the monitor.added reload below fixes it up.
if #ranked > 0 then
    primary   = ranked[1].name
    secondary = ranked[2] and ranked[2].name or nil
end
PRIMARY_MONITOR = primary

for i = 1, 5 do
    hl.workspace_rule({
        workspace  = tostring(i),
        monitor    = primary,
        default    = (i == 1),
        persistent = (i <= 3),
    })
end

for i = 6, 10 do
    hl.workspace_rule({
        workspace  = tostring(i),
        monitor    = secondary,
        default    = (i == 6),
        persistent = (i == 6 and secondary ~= nil),
    })
end

hl.workspace_rule({
    workspace   = "name:gaming",
    monitor     = PRIMARY_MONITOR,
    gaps_in     = 0,
    gaps_out    = 0,
    float_gaps  = 0,
    border_size = 0,
    no_border   = true,
    no_rounding = true,
    no_shadow   = true,
    decorate    = false,
})

-- Debounced so a removed output is gone from get_monitors() and startup's
-- burst of monitor.added events triggers a single reload.
local reloadTimer
local function reloadForMonitors()
    if reloadTimer then reloadTimer:set_enabled(false) end
    reloadTimer = hl.timer(function()
        hl.dispatch(hl.dsp.reload_config())
    end, { timeout = 500, type = "oneshot" })
end

hl.on("monitor.added", reloadForMonitors)
hl.on("monitor.removed", reloadForMonitors)
