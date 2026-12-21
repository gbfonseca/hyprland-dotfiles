-- Window & Layer Rules (Minimal & Essential)

-- Keep size of floating windows
hl.window_rule({ match = { float = true }, persistent_size = true })

-- Picture-in-Picture
hl.window_rule({
    match             = { title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)(.*)$" },
    float             = true,
    keep_aspect_ratio = true,
    size              = { "max(monitor_w, monitor_h)*0.25", "min(monitor_w, monitor_h)*0.25" },
    pin               = true,
})

-- Gaming (Steam / Gamescope)
local gamingApps      = "^(steam_app.*|gamescope)$"
local gamingWorkspace = "name:gaming"

hl.window_rule({ match = { content = "game" }, workspace = gamingWorkspace })
hl.window_rule({ match = { xdg_tag = "^(.*game.*)$" }, workspace = gamingWorkspace, fullscreen = true, fullscreen_state = 2, content = "game", decorate = false, border_size = 0, rounding = 0, sync_fullscreen = true })
hl.window_rule({ match = { class = gamingApps }, workspace = gamingWorkspace })
hl.window_rule({ match = { class = "^(gamescope)$" }, workspace = gamingWorkspace, content = "game", decorate = false, border_size = 0, rounding = 0, fullscreen = true, fullscreen_state = 2, size = { "monitor_w", "monitor_h" }, sync_fullscreen = true })

-- Steam main client & Big Picture Mode pinned to the gaming workspace (primary Quad HD monitor)
hl.window_rule({ match = { class = "^(steam)$", title = "^(Steam)$" }, workspace = gamingWorkspace })
hl.window_rule({ match = { class = "^(steam)$", title = "^(Steam Big Picture Mode)$" }, workspace = gamingWorkspace, content = "game", decorate = false, border_size = 0, rounding = 0, fullscreen = true, fullscreen_state = 2, size = { "monitor_w", "monitor_h" }, sync_fullscreen = true })

-- Float Steam popups/dialogs so they never trigger tiling splits
hl.window_rule({
    match = {
        class = "^(steam)$",
        title = "^(Friends List|Steam Settings|Special Offers|Sign in to Steam|News|Steam - News|Game Properties|Properties|Create Shortcut|Add Non-Steam Game|Screenshots|Music Player|Settings|Controller Configurator|.*Launching\\.{3}.*)$",
    },
    float     = true,
    center    = true,
    workspace = gamingWorkspace,
})
hl.window_rule({
    match = {
        class = "^(steam)$",
        title = "^$",
    },
    float     = true,
    workspace = gamingWorkspace,
})

hl.window_rule({
    match = {
        class         = gamingApps,
        title         = "^(.+)$",
        initial_title = "negative:^(.*\\\\home\\\\.*)$",
    },
    content          = "game",
    decorate         = false,
    border_size      = 0,
    rounding         = 0,
    fullscreen       = true,
    fullscreen_state = 2,
    size             = { "monitor_w", "monitor_h" },
    sync_fullscreen  = true,
})
hl.window_rule({
    match = {
        class         = "^(steam_app.*)$",
        initial_title = "^$",
    },
    center           = true,
    float            = true,
    fullscreen       = false,
    fullscreen_state = 0,
    workspace        = gamingWorkspace,
})

-- Utility Windows
local floatApps = {
    { class = "^(qt[56]ct|nwg-look)$" },
    { class = "^(org\\.pulseaudio\\.pavucontrol|blueman-manager|nm-connection-editor)$" },
    { class = "^(hyprland-share-picker)$" },
    { class = "^(.*[Cc]alc.*)$" },
    { title = "^(Winetricks.*|Protontricks.*)$" },
}
for _, m in ipairs(floatApps) do
    hl.window_rule({ match = m, float = true })
end

-- Common File / Auth Modals
local modalMatches = {
    { title = "^(Open|Authentication Required|Add Folder to Workspace|Choose Files|Save As|Confirm to replace files|File Operation Progress)$" },
    { initial_title = "^(Open File)$" },
    { class = "^([Xx]dg-desktop-portal-gtk)$" },
    { title = "^(File Upload|Choose wallpaper)(.*)$" },
    { class = "^(.*dialog.*)$" },
    { title = "^(.*dialog.*)$" },
}
for _, m in ipairs(modalMatches) do
    hl.window_rule({ match = m, float = true })
end

-- Prevent apps from forcing maximize state
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix empty XWayland drag windows stealing focus
hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Quickshell bar & OSD blur (keep full-screen overlays crisp without blurring desktop behind)
hl.layer_rule({
    name = "quickshell-layers",
    match = {
        namespace = "^quickshell:(bar|osd|notifications)$",
    },
    blur         = true,
    ignore_alpha = 0.2,
})
