pragma Singleton

import Quickshell
import Quickshell.Services.UPower

Singleton {
    readonly property var dev: UPower.displayDevice
    readonly property bool present: !!dev?.ready && dev.isPresent
    readonly property int pct: Math.round((dev?.percentage ?? 0) * 100)
    readonly property int state: dev?.state ?? 0
    readonly property bool charging: state === UPowerDeviceState.Charging
    readonly property bool discharging: state === UPowerDeviceState.Discharging
    readonly property real watts: present && (charging || discharging) ? Math.abs(dev.changeRate) : 0
    readonly property string powerText: watts >= 0.05 ? watts.toFixed(1) + " W" : ""
    readonly property bool full: state === UPowerDeviceState.FullyCharged
    readonly property bool critical: !charging && !full && pct < 15
    readonly property bool accented: charging || full || pct < 30
    readonly property string symbol: charging ? "battery-charging"
        : full || pct >= 90 ? "battery-full"
        : critical ? "battery-critical"
        : pct < 35 ? "battery-low"
        : pct < 65 ? "battery-half" : "battery-high"
}
