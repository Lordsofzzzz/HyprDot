-- ~/.config/hypr/window-rules.lua
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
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

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

-- Frosted launcher: blur the card, ignore the transparent overlay around it
hl.layer_rule({
    name         = "launcher-blur",
    match        = { namespace = "launcher" },
    blur         = true,
    ignore_alpha = 0.2,
})

-- Wallpaper picker: blur the dimmed backdrop (it is a full-screen layer)
hl.layer_rule({
    name         = "wallpaper-picker-blur",
    match        = { namespace = "wallpaper-picker" },
    blur         = true,
    ignore_alpha = 0.2,
})
