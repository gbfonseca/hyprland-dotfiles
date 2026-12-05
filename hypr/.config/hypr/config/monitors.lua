-- Monitor Layout (overridden by ~/.local/state/dotfiles-theme/monitors.lua when saved from Settings UI)

local applied_custom = false
local home = os.getenv("HOME")
if home then
    local ok, custom = pcall(dofile, home .. "/.local/state/dotfiles-theme/monitors.lua")
    if ok and type(custom) == "table" and #custom > 0 then
        for _, m in ipairs(custom) do
            hl.monitor(m)
        end
        applied_custom = true
    end
end

if not applied_custom then
    hl.monitor({
        output   = MONITOR2,
        mode     = "1920x1080@60",
        position = "0x0",
        scale    = "1",
    })

    hl.monitor({
        output   = MONITOR1,
        mode     = "preferred",
        position = "1920x0",
        scale    = "1",
    })
end

-- Fallback for hotplugged monitors
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
