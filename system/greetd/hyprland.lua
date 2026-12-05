-- Minimal Hyprland Lua config exclusively for ReGreet login screen

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "1",
})

hl.config({
    input = {
        kb_layout     = "br",
        kb_model      = "abnt2",
        accel_profile = "flat",
    },
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
    },
    animations = {
        enabled = false,
    },
})

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'regreet; pkill -x Hyprland'")
end)
