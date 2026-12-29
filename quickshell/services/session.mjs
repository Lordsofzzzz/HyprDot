export const POWER_ACTIONS = [
    { id: "lock", label: "Lock", icon: "lock", dangerous: false },
    { id: "suspend", label: "Suspend", icon: "moon", dangerous: false },
    { id: "hibernate", label: "Hibernate", icon: "hibernate", dangerous: false },
    { id: "reboot", label: "Restart", icon: "reboot", dangerous: true },
    { id: "shutdown", label: "Shut down", icon: "shutdown", dangerous: true },
    { id: "logout", label: "Log out", icon: "logout", dangerous: true },
]

export function buildPowerCommand(actionId) {
    switch (actionId) {
    case "lock":
        return ["hyprlock"]
    case "suspend":
        return ["systemctl", "suspend"]
    case "hibernate":
        return ["systemctl", "hibernate"]
    case "reboot":
        return ["systemctl", "reboot"]
    case "shutdown":
        return ["systemctl", "poweroff"]
    case "logout":
        return ["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit"]
    default:
        return null
    }
}

export function buildWorkspaceFocusCommand(workspaceId) {
    if (!Number.isInteger(workspaceId) || workspaceId < 1) return null
    return ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + workspaceId + " })"]
}

export function isInNightLightWindow(now, startTime, endTime) {
    if (!now || !startTime || !endTime || startTime === endTime) return false
    return startTime < endTime
        ? (now >= startTime && now < endTime)
        : (now >= startTime || now < endTime)
}

export function parseBrightnessOutput(text) {
    if (!text || typeof text !== "string") return -1
    const parts = text.trim().split(",")
    if (parts.length < 4) return -1
    const value = parseInt(parts[3], 10)
    if (!Number.isFinite(value) || value < 0 || value > 100) return -1
    return value
}

export function clampBrightnessPercent(value) {
    if (!Number.isFinite(value)) return 1
    return Math.max(1, Math.min(100, Math.round(value)))
}

export function formatBrightnessOsd(pct) {
    const clamped = Number.isFinite(pct) ? Math.max(0, Math.min(100, pct)) : 0
    return {
        icon: clamped < 34 ? "brightness-low" : "brightness",
        label: clamped + "%",
        progress: clamped / 100,
    }
}
