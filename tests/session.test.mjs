import test from "node:test"
import assert from "node:assert/strict"
import {
    POWER_ACTIONS,
    buildPowerCommand,
    buildWorkspaceFocusCommand,
    isInNightLightWindow,
    parseBrightnessOutput,
    clampBrightnessPercent,
    formatBrightnessOsd,
} from "../quickshell/services/session.mjs"

test("POWER_ACTIONS exposes all six entries with expected confirmation flags", () => {
    assert.deepEqual(POWER_ACTIONS.map(a => a.id), ["lock", "suspend", "hibernate", "reboot", "shutdown", "logout"])
    assert.deepEqual(POWER_ACTIONS.filter(a => a.dangerous).map(a => a.id), ["reboot", "shutdown", "logout"])
    for (const action of POWER_ACTIONS) {
        assert.ok(action.label.length > 0)
        assert.ok(action.icon.length > 0)
    }
})

test("buildPowerCommand maps all actions and unifies logout with hyprshutdown fallback", () => {
    assert.deepEqual(buildPowerCommand("lock"), ["hyprlock"])
    assert.deepEqual(buildPowerCommand("suspend"), ["systemctl", "suspend"])
    assert.deepEqual(buildPowerCommand("hibernate"), ["systemctl", "hibernate"])
    assert.deepEqual(buildPowerCommand("reboot"), ["systemctl", "reboot"])
    assert.deepEqual(buildPowerCommand("shutdown"), ["systemctl", "poweroff"])
    assert.deepEqual(
        buildPowerCommand("logout"),
        ["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit"]
    )
    assert.equal(buildPowerCommand("unknown"), null)
})

test("buildWorkspaceFocusCommand validates positive integer workspace IDs", () => {
    assert.deepEqual(buildWorkspaceFocusCommand(1), ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = 1 })"])
    assert.deepEqual(buildWorkspaceFocusCommand(10), ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = 10 })"])
    assert.equal(buildWorkspaceFocusCommand(0), null)
    assert.equal(buildWorkspaceFocusCommand(-2), null)
    assert.equal(buildWorkspaceFocusCommand(1.5), null)
    assert.equal(buildWorkspaceFocusCommand(Number.NaN), null)
})

test("isInNightLightWindow handles daytime, midnight-wrap, boundaries, and equal times", () => {
    // Daytime window 08:00..18:00
    assert.equal(isInNightLightWindow("07:59", "08:00", "18:00"), false)
    assert.equal(isInNightLightWindow("08:00", "08:00", "18:00"), true)
    assert.equal(isInNightLightWindow("12:30", "08:00", "18:00"), true)
    assert.equal(isInNightLightWindow("18:00", "08:00", "18:00"), false)

    // Midnight-wrap window 20:00..07:00
    assert.equal(isInNightLightWindow("19:59", "20:00", "07:00"), false)
    assert.equal(isInNightLightWindow("20:00", "20:00", "07:00"), true)
    assert.equal(isInNightLightWindow("23:59", "20:00", "07:00"), true)
    assert.equal(isInNightLightWindow("00:00", "20:00", "07:00"), true)
    assert.equal(isInNightLightWindow("06:59", "20:00", "07:00"), true)
    assert.equal(isInNightLightWindow("07:00", "20:00", "07:00"), false)

    // Equal or missing bounds
    assert.equal(isInNightLightWindow("12:00", "08:00", "08:00"), false)
    assert.equal(isInNightLightWindow("", "08:00", "18:00"), false)
})

test("parseBrightnessOutput, clampBrightnessPercent, and formatBrightnessOsd", () => {
    assert.equal(parseBrightnessOutput("intel_backlight,backlight,12000,50%,24000\n"), 50)
    assert.equal(parseBrightnessOutput("intel_backlight,backlight,0,0%,24000\n"), 0)
    assert.equal(parseBrightnessOutput("intel_backlight,backlight,24000,100%,24000\n"), 100)
    assert.equal(parseBrightnessOutput("intel_backlight,backlight,99,150%,24000"), -1)
    assert.equal(parseBrightnessOutput("malformed"), -1)
    assert.equal(parseBrightnessOutput(""), -1)

    assert.equal(clampBrightnessPercent(0), 1)
    assert.equal(clampBrightnessPercent(-5), 1)
    assert.equal(clampBrightnessPercent(120), 100)
    assert.equal(clampBrightnessPercent(42.6), 43)
    assert.equal(clampBrightnessPercent(Number.NaN), 1)

    assert.deepEqual(formatBrightnessOsd(20), { icon: "brightness-low", label: "20%", progress: 0.2 })
    assert.deepEqual(formatBrightnessOsd(34), { icon: "brightness", label: "34%", progress: 0.34 })
    assert.deepEqual(formatBrightnessOsd(100), { icon: "brightness", label: "100%", progress: 1 })
})
