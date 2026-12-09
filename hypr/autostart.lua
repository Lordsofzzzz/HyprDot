-- ~/.config/hypr/autostart.lua
hl.on("hyprland.start", function()
    -- restore wallpaper; renders Colors.qml first if missing (Quickshell needs it)
    hl.exec_cmd("~/.config/scripts/theme-apply restore")
    hl.exec_cmd("pgrep -x hypridle >/dev/null || hypridle")
    hl.exec_cmd("pgrep -x quickshell >/dev/null || QS_NO_RELOAD_POPUP=1 quickshell")
end)
