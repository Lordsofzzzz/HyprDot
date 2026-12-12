-- ~/.config/hypr/hyprland.lua
-- Hyprland 0.55+ — Lua config entry point
require("monitors")
require("autostart")
require("settings")
require("curves")
require("animations")
require("keybinds")
require("window-rules")

-- Load generated border colors at startup and on reload.
local config = os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config"
local colors = config .. "/hypr/hyprland-colors.lua"
local file = io.open(colors, "r")
if file then
    file:close()
    dofile(colors)
end
