-- Look & Feel (Tokyo Night)

hl.config({
    general = {
        gaps_in                 = 4,
        gaps_out                = 8,
        border_size             = 2,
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
        rounding           = 8,
        dim_special        = 0.3,
        active_opacity     = 1.0,
        inactive_opacity   = 0.96,
        fullscreen_opacity = 1.0,
        blur = {
            enabled = true,
            size    = 5,
            passes  = 2,
            special = true,
        },
    },
})
