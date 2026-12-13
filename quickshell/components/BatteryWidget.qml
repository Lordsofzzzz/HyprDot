import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "../"

RowLayout {
    spacing: Config.tightSpacing

    readonly property var dev: UPower.displayDevice
    readonly property int pct: dev ? Math.round(dev.percentage * 100) : 0
    readonly property int state: dev ? dev.state : 0
    readonly property bool charging: state === UPowerDeviceState.Charging || state === UPowerDeviceState.PendingCharge
    readonly property bool full: state === UPowerDeviceState.FullyCharged
    readonly property bool critical: !charging && !full && pct < 15

    visible: !!dev && dev.ready && dev.isPresent

    Text {
        font.family: "Phosphor-Fill"
        font.pixelSize: Config.fontSize
        text: charging ? "\uE0BC"
            : full || pct >= 90 ? "\uE7C4"
            : critical ? "\uE0CA"
            : pct < 35 ? "\uE7BE"
            : pct < 65 ? "\uE7C0"
            : "\uE7C2"
        color: critical ? Colors.urgent
             : charging || full || pct < 30 || hover.hovered ? Colors.accent
             : Colors.fg
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    Text {
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: critical ? Colors.urgent : hover.hovered ? Colors.accent : Colors.fg
        text: full ? "Full" : pct + "%"
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    HoverHandler { id: hover }
}
