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
dofile(config .. "/hypr/hyprland-colors.lua")
