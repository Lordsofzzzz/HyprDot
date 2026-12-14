import QtQuick
import QtQuick.Layouts
import "../services"
import "../"

RowLayout {
    spacing: Config.tightSpacing

    visible: BatteryStatus.present

    BarIcon {
        symbol: BatteryStatus.symbol
        color: BatteryStatus.critical ? Colors.urgent
             : BatteryStatus.accented || hover.hovered ? Colors.accent : Colors.fg
    }

    Text {
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: BatteryStatus.critical ? Colors.urgent : hover.hovered ? Colors.accent : Colors.fg
        text: BatteryStatus.full ? "Full" : BatteryStatus.pct + "%"
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    HoverHandler { id: hover }
}
