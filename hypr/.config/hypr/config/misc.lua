-- Miscellaneous & Gaming Performance Settings

hl.config({
    dwindle = {
        preserve_split = true,
    },
    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        middle_click_paste       = false,
        mouse_move_enables_dpms  = true,
        key_press_enables_dpms   = true,
        vrr                      = 3,
    },
    render = {
        direct_scanout = 2,
    },
    xwayland = {
        force_zero_scaling = true,
    },
})
