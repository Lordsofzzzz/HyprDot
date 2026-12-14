import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../"

Row {
    id: wsRow
    required property var screen
    spacing: Config.spacing
    readonly property int focusedId: Hyprland.focusedWorkspace?.id ?? 0

    Process { id: wsSwitch }

    Repeater {
        model: 10

        delegate: Item {
            readonly property var hyprMon: Hyprland.monitorFor(wsRow.screen)
            readonly property var ws: Hyprland.workspaces.values.find(w => w.id === index + 1)
            readonly property bool exists: ws !== undefined
            readonly property int toplevelCount: exists ? ws.toplevels.values.length : 0
            readonly property bool isFocused: wsRow.focusedId === index + 1
            readonly property bool isUrgent: exists ? ws.urgent : false
            readonly property bool onScreen: !hyprMon || !exists || (ws.monitor !== undefined && ws.monitor === hyprMon)

            visible: (index < 3) || isFocused || (exists && toplevelCount > 0 && onScreen)

            implicitWidth: 24
            implicitHeight: 20

            Rectangle {
                anchors.centerIn: parent
                visible: isUrgent || isFocused
                width: 14
                height: 14
                radius: 3
                color: isUrgent ? Colors.urgent : Colors.accent
            }

            Text {
                visible: !isFocused && !isUrgent
                anchors.centerIn: parent
                text: index + 1
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: toplevelCount > 0 ? Colors.fg : Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.25)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    wsSwitch.command = ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + (index + 1) + " })"]
                    wsSwitch.running = true
                }
            }
        }
    }
}
