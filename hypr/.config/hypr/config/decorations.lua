-- Look & Feel (Synced with Quickshell Theme & Settings UI)

local ui = {
    gaps_in            = 4,
    gaps_out           = 8,
    border_size        = 2,
    rounding           = 10,
    blur_enabled       = true,
    blur_passes        = 2,
    inactive_opacity   = 0.96,
    animations_enabled = true,
}

local home = os.getenv("HOME")
if home then
    local ok, loaded = pcall(dofile, home .. "/.local/state/dotfiles-theme/hypr-settings.lua")
    if ok and type(loaded) == "table" then
        for k, v in pairs(loaded) do
            ui[k] = v
        end
    end
end

hl.config({
    general = {
        gaps_in                 = ui.gaps_in,
        gaps_out                = ui.gaps_out,
        border_size             = ui.border_size,
        extend_border_grab_area = 10,
        resize_on_border        = true,
        col = {
            active_border = {
                colors = { TN_BLUE, TN_PURPLE },
                angle  = 45,
            },
            inactive_border = TN_BORDER,
        },
    },
    group = {
        col = {
            border_active          = TN_BLUE,
            border_inactive        = TN_BORDER,
            border_locked_active   = TN_PURPLE,
            border_locked_inactive = TN_BORDER,
        },
        groupbar = {
            col = {
                active          = TN_BLUE,
                inactive        = TN_BG_ALT,
                locked_active   = TN_PURPLE,
                locked_inactive = TN_BG_ALT,
            },
        },
    },
    decoration = {
        rounding           = ui.rounding,
        dim_special        = 0.3,
        active_opacity     = 1.0,
        inactive_opacity   = ui.inactive_opacity,
        fullscreen_opacity = 1.0,
        blur = {
            enabled = ui.blur_enabled,
            size    = 5,
            passes  = ui.blur_passes,
            special = true,
        },
    },
    animations = {
        enabled = ui.animations_enabled,
    },
})
