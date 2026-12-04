-- Monitor Layout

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

-- Fallback for hotplugged monitors
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
