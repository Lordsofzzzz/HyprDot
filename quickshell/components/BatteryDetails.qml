import QtQuick
import QtQuick.Layouts
import "../services"
import "../"

ColumnLayout {
    id: root
    spacing: 18

    Binding {
        target: Telemetry
        property: "batteryDetailsOpen"
        value: true
    }

    readonly property var info: Telemetry.batteryDetails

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
        label: root.info.headerLabel
        value: root.info.headerValue
    }
    Rectangle {
        visible: root.info.present
        Layout.fillWidth: true
        implicitHeight: 2
        color: Config.glassBorder
        Rectangle {
            width: parent.width * Math.min(100, Math.max(0, root.info.percent)) / 100
            height: parent.height
            color: root.info.urgent ? Colors.urgent : Colors.accent
        }
    }
    Repeater {
        model: root.info.rows
        Reading {
            required property var modelData
            label: modelData[0]
            value: modelData[1]
        }
    }
    Sparkline {
        Layout.fillWidth: true
        implicitHeight: 36
        visible: root.info.showSparkline
        metric: "watts"
        samples: Telemetry.batterySamples
        maximum: Telemetry.batteryPowerMaximum
    }
}
