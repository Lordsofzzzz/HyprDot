import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import Quickshell.Services.UPower
import "../services"
import "../"

StackLayout {
    id: root
    currentIndex: selection ? 1 : 0
    signal opened()
    property Item selection: null
    readonly property string metric: selection?.metric ?? ""
    readonly property string heading: selection ? monitor.snapshot.model || selection.text : "System"
    required property SystemMonitor monitor
    readonly property string uptime: monitor.uptime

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
        property real value: root.monitor.current[metric] ?? NaN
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
                    samples: root.monitor.samples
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
        Stat { text: "CPU"; metric: "cpu"; detail: root.monitor.temp(root.monitor.current.temp) }
        Repeater {
            model: root.monitor.gpuIds
            Stat {
                required property string modelData
                readonly property var card: root.monitor.cards[modelData]
                metric: modelData
                text: card?.label ?? "GPU"
                detail: ["suspended", "suspending"].includes(card?.state) ? "Inactive"
                    : !root.monitor.current.time ? ""
                    : card?.awakeTime ? "Awake time"
                    : root.monitor.temp(card?.temperature) || (Number.isFinite(value) ? "" : "Unavailable")
            }
        }
        Stat { text: "Memory"; metric: "ram"; detail: root.monitor.size(root.monitor.current.memory) }
        Stat { text: "Storage"; metric: "disk"; gauge: true; detail: root.monitor.size(root.monitor.current.storage) }
        Stat {
            visible: BatteryStatus.present
            text: "Battery"
            metric: "battery"
            gauge: true
            value: BatteryStatus.pct
            detail: BatteryStatus.powerText ? (BatteryStatus.charging ? "+" : "−") + BatteryStatus.powerText
                : BatteryStatus.state === UPowerDeviceState.PendingCharge ? "On hold"
                : BatteryStatus.full ? "Full" : UPowerDeviceState.toString(BatteryStatus.state)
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
                    text: "↑  " + root.monitor.rate(root.monitor.current.up)
                }
                Label {
                    color: network.highlighted ? Colors.accent : Colors.dim
                    text: "↓  " + root.monitor.rate(root.monitor.current.down)
                }
            }
        }
    }

    Component { id: batteryPage; BatteryDetails {} }
    Component { id: resourcePage; ResourceDetails { monitor: root.monitor } }

    Loader {
        Layout.fillWidth: true
        active: !!root.selection
        sourceComponent: root.metric === "battery" ? batteryPage : resourcePage
    }
}
