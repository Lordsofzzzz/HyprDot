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

local frosted_layers = {
    { name = "bar-blur",              namespace = "quickshell-bar" },
    { name = "launcher-blur",         namespace = "launcher" },
    { name = "wallpaper-picker-blur", namespace = "wallpaper-picker" },
    { name = "powermenu-blur",        namespace = "powermenu" },
    { name = "calendar-panel-blur",   namespace = "calendar-panel" },
    { name = "notifications-blur",    namespace = "quickshell-notifications" },
    { name = "osd-blur",              namespace = "quickshell-osd" },
    { name = "quick-settings-blur",   namespace = "quick-settings" },
}

for _, layer in ipairs(frosted_layers) do
    hl.layer_rule({
        name         = layer.name,
        match        = { namespace = layer.namespace },
        blur         = true,
        ignore_alpha = 0.2,
    })
end
