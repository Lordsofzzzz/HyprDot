-- ~/.config/hypr/autostart.lua
hl.on("hyprland.start", function()
    -- A saved selection starts Quickshell once its colors are ready.
    hl.exec_cmd([["${XDG_CONFIG_HOME:-$HOME/.config}/scripts/theme-apply" restore]])
    hl.exec_cmd("pgrep -x hypridle >/dev/null || hypridle")
end)
