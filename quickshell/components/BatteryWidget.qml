import QtQuick
import QtQuick.Layouts
import "../services"
import "../"

RowLayout {
    spacing: Config.tightSpacing

    visible: Telemetry.batteryPresent

    BarIcon {
        symbol: Telemetry.batterySymbol
        color: Telemetry.batteryCritical ? Colors.urgent
             : Telemetry.batteryAccented || hover.hovered ? Colors.accent : Colors.fg
    }

    Text {
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: Telemetry.batteryCritical ? Colors.urgent : hover.hovered ? Colors.accent : Colors.fg
        text: Telemetry.batteryBarLabel
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    HoverHandler { id: hover }
}
