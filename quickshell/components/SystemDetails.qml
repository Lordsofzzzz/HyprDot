import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "../services"
import "../"

StackLayout {
    id: root
    currentIndex: selection ? 1 : 0
    signal opened()
    property Item selection: null
    readonly property string metric: selection?.metric ?? ""
    readonly property string heading: selection ? Telemetry.describeHeading(metric, selection.text) : "System"
    readonly property string uptime: Telemetry.uptime

    Component.onCompleted: {
        overview.ensurePolished()
        root.ensurePolished()
    }

    function leave() {
        const button = selection
        selection = null
        button.forceActiveFocus(Qt.OtherFocusReason)
    }

    component Label: Text {
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: Colors.fg
    }

    component Resource: Controls.AbstractButton {
        id: button
        readonly property bool highlighted: hovered || visualFocus
        required property string metric
        Layout.fillWidth: true
        implicitHeight: 32
        padding: 0
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        background: null
        onClicked: {
            root.selection = button
            root.opened()
        }
    }

    component Stat: Resource {
        id: row
        required property string detail
        property real value: Telemetry.current[metric] ?? NaN
        property bool gauge: false
        contentItem: RowLayout {
            spacing: 14
            Label {
                Layout.preferredWidth: 66
                text: row.text
                color: row.highlighted ? Colors.accent : Colors.fg
            }
            Item {
                Layout.fillWidth: true
                implicitHeight: 24
                Sparkline {
                    anchors.fill: parent
                    visible: !row.gauge
                    samples: Telemetry.samples
                    metric: row.metric
                }
                Rectangle {
                    visible: row.gauge && Number.isFinite(row.value)
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 2
                    color: Config.glassBorder
                    Rectangle {
                        height: parent.height
                        width: parent.width * (row.value || 0) / 100
                        color: Colors.accent
                    }
                }
            }
            Label {
                Layout.preferredWidth: 46
                horizontalAlignment: Text.AlignRight
                text: Number.isFinite(row.value) ? Math.round(row.value) + "%" : "—"
            }
            Label {
                Layout.preferredWidth: 84
                horizontalAlignment: Text.AlignRight
                color: Colors.dim
                font.pixelSize: Config.tinyFontSize
                text: row.detail
            }
        }
    }

    ColumnLayout {
        id: overview
        spacing: 8
        Stat { text: "CPU"; metric: "cpu"; detail: Telemetry.formatTemp(Telemetry.current.temp) }
        Repeater {
            model: Telemetry.gpuIds
            Stat {
                required property string modelData
                readonly property var info: Telemetry.describeGpuOverview(modelData)
                metric: modelData
                text: info.label
                detail: info.detail
            }
        }
        Stat { text: "Memory"; metric: "ram"; detail: Telemetry.formatBytes(Telemetry.current.memoryBytes) }
        Stat { text: "Storage"; metric: "disk"; gauge: true; detail: Telemetry.formatBytes(Telemetry.current.storageBytes) }
        Stat {
            visible: Telemetry.batteryPresent
            text: "Battery"
            metric: "battery"
            gauge: true
            value: Telemetry.batteryPercent
            detail: Telemetry.batteryOverviewDetail
        }
        Resource {
            id: network
            Layout.topMargin: 12
            text: "Network"
            metric: "net"
            contentItem: RowLayout {
                Label {
                    Layout.fillWidth: true
                    color: network.highlighted ? Colors.accent : Colors.dim
                    text: "↑  " + Telemetry.formatRate(Telemetry.current.up)
                }
                Label {
                    color: network.highlighted ? Colors.accent : Colors.dim
                    text: "↓  " + Telemetry.formatRate(Telemetry.current.down)
                }
            }
        }
    }

    Component { id: batteryPage; BatteryDetails {} }
    Component { id: resourcePage; ResourceDetails { metric: root.metric } }

    Loader {
        Layout.fillWidth: true
        active: !!root.selection
        sourceComponent: root.metric === "battery" ? batteryPage : resourcePage
    }
}
