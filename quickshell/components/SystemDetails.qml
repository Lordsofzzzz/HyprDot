import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "../services"
import "../"

StackLayout {
    id: root
    currentIndex: selection ? 1 : 0
    signal opened()
    signal moveUp()
    signal backRequested()
    property Item selection: null
    readonly property string metric: selection?.metric ?? ""
    readonly property string heading: selection ? Telemetry.describeHeading(metric, selection.text) : "System"
    readonly property string uptime: Telemetry.uptime

    Component.onCompleted: {
        overview.ensurePolished()
        root.ensurePolished()
    }

    function visibleResources() {
        const rows = []
        for (let i = 0; i < overview.children.length; i++) {
            const c = overview.children[i]
            if (c.visible && typeof c.metric === "string") rows.push(c)
        }
        return rows
    }

    function focusFirstRow() {
        const rows = visibleResources()
        if (rows.length > 0) rows[0].forceActiveFocus(Qt.TabFocusReason)
    }

    function stepRow(row, delta) {
        const rows = visibleResources()
        const idx = rows.indexOf(row)
        if (idx < 0) return
        const next = idx + delta
        if (next < 0) root.moveUp()
        else if (next < rows.length) rows[next].forceActiveFocus(delta > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }

    function leave() {
        const button = selection
        selection = null
        button.forceActiveFocus(Qt.TabFocusReason)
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
        Keys.onUpPressed: root.stepRow(button, -1)
        Keys.onDownPressed: root.stepRow(button, 1)
        Keys.onLeftPressed: root.backRequested()
        Keys.onRightPressed: click()
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Item {
            Rectangle {
                x: -8
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: button.visualFocus ? 14 : 0
                radius: 1
                color: Colors.accent
                opacity: button.visualFocus ? 1 : 0
                Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 100 } }
            }
        }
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
                Behavior on color { ColorAnimation { duration: 100 } }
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
                color: Colors.fg
                text: Number.isFinite(row.value) ? Math.round(row.value) + "%" : "—"
            }
            Label {
                Layout.preferredWidth: 84
                horizontalAlignment: Text.AlignRight
                color: row.highlighted ? Colors.fg : Colors.dim
                font.pixelSize: Config.tinyFontSize
                text: row.detail
                Behavior on color { ColorAnimation { duration: 100 } }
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
                    Behavior on color { ColorAnimation { duration: 100 } }
                }
                Label {
                    color: network.highlighted ? Colors.accent : Colors.dim
                    text: "↓  " + Telemetry.formatRate(Telemetry.current.down)
                    Behavior on color { ColorAnimation { duration: 100 } }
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
