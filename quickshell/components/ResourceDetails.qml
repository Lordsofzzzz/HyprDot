import QtQuick
import QtQuick.Layouts
import "../"
import "../services"

ColumnLayout {
    id: root
    required property string metric
    readonly property var detail: Telemetry.describeResource(metric)
    spacing: 14

    Sparkline {
        Layout.fillWidth: true
        implicitHeight: 56
        samples: Telemetry.samples
        metric: root.detail.sparklineMetric
        maximum: root.detail.sparklineMaximum
        visible: root.detail.sparklineVisible
    }

    Repeater {
        model: root.detail.rows
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: 16
            Text {
                text: parent.modelData[0]
                textFormat: Text.PlainText
                color: Colors.dim
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
            }
            Text {
                Layout.fillWidth: true
                text: parent.modelData[1]
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignRight
                wrapMode: Text.Wrap
                color: Colors.fg
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
            }
        }
    }
}
