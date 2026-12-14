import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.UPower
import "../services"
import "../"

ColumnLayout {
    id: root
    spacing: 18

    readonly property var dev: BatteryStatus.dev
    readonly property var batteries: UPower.devices.values.filter(d => d.ready && d.isLaptopBattery && d.isPresent)
    readonly property var pack: batteries.length === 1 ? batteries[0] : null
    readonly property string base: pack?.nativePath ? "/sys/class/power_supply/" + pack.nativePath + "/" : ""
    readonly property int percent: BatteryStatus.pct
    readonly property bool charging: BatteryStatus.charging
    readonly property bool discharging: BatteryStatus.discharging
    readonly property real seconds: charging ? dev.timeToFull : discharging ? dev.timeToEmpty : 0
    readonly property int minutes: Math.ceil(seconds / 60)
    readonly property int limit: Number(threshold.text()) || 0
    readonly property int cycles: Number(counter.text()) || 0

    FileView {
        id: threshold
        path: root.base ? root.base + "charge_control_end_threshold" : ""
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: counter
        path: root.base ? root.base + "cycle_count" : ""
        blockLoading: true
        printErrors: false
    }

    component Reading: RowLayout {
        required property string label
        required property string value
        Text {
            Layout.fillWidth: true
            text: parent.label
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.dim
        }
        Text {
            text: parent.value
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.fg
        }
    }

    Reading {
        label: root.dev?.isPresent ? root.percent + "%" : "Battery unavailable"
        value: !root.dev?.isPresent ? ""
            : root.dev.state === UPowerDeviceState.PendingCharge
                ? (root.limit > 0 && root.percent >= root.limit ? "At charge limit" : "Not charging")
            : UPowerDeviceState.toString(root.dev.state)
    }
    Rectangle {
        visible: !!root.dev?.isPresent
        Layout.fillWidth: true
        implicitHeight: 2
        color: Config.glassBorder
        Rectangle {
            width: parent.width * Math.min(100, Math.max(0, root.percent)) / 100
            height: parent.height
            color: root.discharging && root.percent < 15 ? Colors.urgent : Colors.accent
        }
    }
    Reading {
        visible: root.minutes > 0
        label: root.charging ? "Time until full" : "Time remaining"
        value: (root.minutes >= 60 ? Math.floor(root.minutes / 60) + " h " : "") + root.minutes % 60 + " min"
    }
    Reading {
        visible: root.limit > 0 && root.limit < 100
        label: "Charge limit"
        value: root.limit + "%"
    }
    Reading {
        visible: !!root.pack?.healthSupported
        label: "Battery health"
        value: (root.pack?.healthPercentage ?? 0).toFixed(1) + "%"
    }
    Reading {
        visible: root.cycles > 0
        label: "Charge cycles"
        value: String(root.cycles)
    }
    Reading {
        visible: BatteryStatus.powerText !== ""
        label: root.charging ? "Charging power" : "Power draw"
        value: BatteryStatus.powerText
    }
    Sparkline {
        id: power
        Layout.fillWidth: true
        implicitHeight: 36
        visible: BatteryStatus.powerText !== ""
        metric: "watts"
        samples: []
        maximum: Math.max(1, ...samples.map(s => s.watts)) * 1.1

        Timer {
            running: power.visible
            interval: 1000
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                const time = Date.now() / 1000
                const history = power.samples.filter(s => time - s.time <= 30 && s.charging === root.charging)
                power.samples = history.concat({ time, charging: root.charging, watts: BatteryStatus.watts })
            }
        }
    }
}
