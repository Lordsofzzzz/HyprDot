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

hl.layer_rule({
    name         = "bar-blur",
    match        = { namespace = "quickshell-bar" },
    blur         = true,
    ignore_alpha = 0.2,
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

-- Power menu: frosted card, ignore the transparent overlay around it
hl.layer_rule({
    name         = "powermenu-blur",
    match        = { namespace = "powermenu" },
    blur         = true,
    ignore_alpha = 0.2,
})

-- Calendar panel and notification toasts: frosted cards
hl.layer_rule({
    name         = "calendar-panel-blur",
    match        = { namespace = "calendar-panel" },
    blur         = true,
    ignore_alpha = 0.2,
})

hl.layer_rule({
    name         = "notifications-blur",
    match        = { namespace = "quickshell-notifications" },
    blur         = true,
    ignore_alpha = 0.2,
})

-- OSD: frosted card, ignore the transparent area around it
hl.layer_rule({
    name         = "osd-blur",
    match        = { namespace = "quickshell-osd" },
    blur         = true,
    ignore_alpha = 0.2,
})

hl.layer_rule({
    name         = "quick-settings-blur",
    match        = { namespace = "quick-settings" },
    blur         = true,
    ignore_alpha = 0.2,
})
