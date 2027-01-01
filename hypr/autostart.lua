-- ~/.config/hypr/autostart.lua
hl.on("hyprland.start", function()
    hl.exec_cmd([[
        config="${XDG_CONFIG_HOME:-$HOME/.config}"
        export QS_NO_RELOAD_POPUP=1
        if ! "$config/scripts/theme-apply" restore; then
            quickshell -p "$config/quickshell/picker.qml" || exit 1
        fi
        exec quickshell --no-duplicate
    ]])
    hl.exec_cmd("pgrep -x hypridle >/dev/null || hypridle")
    hl.exec_cmd([[
        config="${XDG_CONFIG_HOME:-$HOME/.config}"
        if command -v wl-paste >/dev/null 2>&1 && command -v cliphist >/dev/null 2>&1; then
            pgrep -f "scripts/clipboard-store" >/dev/null || {
                wl-paste --type text --watch "$config/scripts/clipboard-store" &
                wl-paste --type image --watch "$config/scripts/clipboard-store" &
            }
        fi
    ]])
end)
