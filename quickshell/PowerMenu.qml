// ── Power Menu overlay ─────────────────────────────────────────────
// Full-screen transparent overlay with a centered power-option card.
// Arrow keys navigate, Enter selects, and Escape dismisses.

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl
import Quickshell
import "."
import "components"
import "services"

OverlayWindow {
    id: root

    overlayId: "powermenu"
    layerNamespace: "powermenu"
    shortcutName: "powermenu"
    shortcutDescription: "Toggle powermenu"

    readonly property var actions: Session.powerActions

    // ── Keyboard navigation state ──────────────────────────────
    property int currentIndex: 0
    property bool confirming: false
    onCurrentIndexChanged: confirming = false

    function move(delta) {
        currentIndex = (currentIndex + delta + actions.length) % actions.length
    }

    function activate(index) {
        if (!visible || index < 0 || index >= actions.length) return
        currentIndex = index
        const action = actions[index]
        if (action.dangerous && !confirming) {
            confirming = true
            return
        }
        confirming = false
        Session.runPowerAction(action.id)
        root.dismiss()
    }

    // ── Focus catcher for keyboard events ────────────────────
    Item {
        id: focusCatcher
        focus: true
        Keys.onEscapePressed: {
            if (root.confirming) {
                root.confirming = false
            } else {
                root.dismiss()
            }
        }
        Keys.onLeftPressed: root.move(-1)
        Keys.onRightPressed: root.move(1)
        Keys.onUpPressed: root.move(grid.columns < root.actions.length ? -grid.columns : -1)
        Keys.onDownPressed: root.move(grid.columns < root.actions.length ? grid.columns : 1)
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.activate(root.currentIndex) }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.activate(root.currentIndex) }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) root.activate(root.currentIndex) }
        Keys.onTabPressed: root.move(1)
        Keys.onBacktabPressed: root.move(-1)
    }

    onVisibleChanged: {
        if (visible) {
            currentIndex = 0
            confirming = false
            focusCatcher.forceActiveFocus()
        }
    }

    // ── Transparent click-outside backdrop ─────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: root.dismiss()

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: Math.min(624, parent.width - 24)
            height: grid.implicitHeight + 64
            radius: Config.squareRadius
            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)
            border.color: Config.glassBorder

            MouseArea { anchors.fill: parent }

            GridLayout {
                id: grid
                anchors.centerIn: parent
                width: parent.width - 48
                columns: width >= 480 ? 6 : 3
                columnSpacing: 0
                rowSpacing: 12

                Repeater {
                    model: root.actions

                    delegate: Item {
                        id: button
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.currentIndex === index
                        readonly property color tint: modelData.dangerous ? Colors.urgent : Colors.accent

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 76
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.label
                        Accessible.onPressAction: root.activate(index)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 12

                            IconImage {
                                Layout.alignment: Qt.AlignHCenter
                                source: "icons/" + button.modelData.icon + ".svg"
                                sourceSize: Qt.size(24, 24)
                                color: button.selected ? button.tint : Colors.fg
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: button.modelData.label
                                font.family: "Inter"
                                font.pixelSize: Config.tinyFontSize
                                color: button.selected ? button.tint : Colors.dim
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.currentIndex = button.index
                            onClicked: root.activate(button.index)
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                visible: root.confirming
                text: "Select again to confirm   ·   Esc to cancel"
                font.family: "Inter"
                font.pixelSize: Config.tinyFontSize
                color: Colors.fg
            }
        }
    }
}
