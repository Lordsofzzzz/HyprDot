// ── Power Menu overlay ─────────────────────────────────────────────
// Full-screen transparent overlay with a centered power-option card.
// Arrow keys navigate, Enter selects, and Escape dismisses.

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "."

PanelWindow {
    id: root

    // ── Interface ──────────────────────────────────────────────
    visible: false
    signal requestClose()
    signal requestToggle()

    onRequestToggle: root.toggle()
    onRequestClose: root.close()

    function toggle() {
        if (closing) {
            closing = false
            closeAnim.stop()
            contentItem.opacity = 1
        } else if (visible) {
            close()
        } else {
            visible = true
        }
    }

    function close() {
        if (!visible && !closing) return
        if (closing) return
        confirming = false
        closing = true
        closeAnim.start()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "powermenu"

    HyprlandFocusGrab {
        id: focusGrab
        windows: [root]
        active: root.visible
        onCleared: root.requestClose()
    }

    GlobalShortcut {
        name: "powermenu"
        description: "Toggle powermenu"
        onPressed: root.toggle()
    }

    Process {
        id: proc
        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.length > 0)
                    print("[powermenu] stderr:", this.text)
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                print("[powermenu] command failed with exit code", exitCode)
        }
    }

    function run(cmd) {
        proc.exec(["sh", "-c", cmd])
        root.requestClose()
    }

    // ── Animation state ────────────────────────────────────
    property bool closing: false

    SequentialAnimation {
        id: closeAnim
        NumberAnimation {
            target: root
            property: "contentItem.opacity"
            to: 0
            duration: Config.animationDuration
        }
        ScriptAction {
            script: {
                root.closing = false
                root.visible = false
            }
        }
    }

    // ── Keyboard navigation state ──────────────────────────────
    property int currentIndex: 0
    property bool confirming: false
    onCurrentIndexChanged: confirming = false

    function move(delta) {
        currentIndex = (currentIndex + delta + actions.count) % actions.count
    }

    function activate(index) {
        if (closing || !visible) return
        currentIndex = index
        const action = actions.get(index)
        if (action.dangerous && !confirming) {
            confirming = true
            return
        }
        confirming = false
        switch (action.btnAction) {
            case "lock":     root.run("hyprlock"); break
            case "suspend":  root.run("systemctl suspend"); break
            case "hibernate":root.run("systemctl hibernate"); break
            case "reboot":   root.run("systemctl reboot"); break
            case "shutdown": root.run("systemctl poweroff"); break
            case "logout":   root.run("hyprctl dispatch exit"); break
        }
    }

    // ── Focus catcher for keyboard events ────────────────────
    Item {
        id: focusCatcher
        focus: true
        Keys.onEscapePressed: {
            if (root.confirming) {
                root.confirming = false
            } else {
                root.requestClose()
            }
        }
        Keys.onLeftPressed: root.move(-1)
        Keys.onRightPressed: root.move(1)
        Keys.onUpPressed: root.move(grid.columns < actions.count ? -grid.columns : -1)
        Keys.onDownPressed: root.move(grid.columns < actions.count ? grid.columns : 1)
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.activate(root.currentIndex) }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.activate(root.currentIndex) }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) root.activate(root.currentIndex) }
        Keys.onTabPressed: root.move(1)
        Keys.onBacktabPressed: root.move(-1)
    }

    onVisibleChanged: {
        if (visible) {
            contentItem.opacity = 1
            currentIndex = 0
            confirming = false
            focusCatcher.forceActiveFocus()
        }
    }

    // ── Transparent click-outside backdrop ─────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: root.requestClose()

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
                    model: ListModel {
                        id: actions
                        ListElement { btnLabel: "Lock";      btnAction: "lock";      dangerous: false }
                        ListElement { btnLabel: "Suspend";   btnAction: "suspend";   dangerous: false }
                        ListElement { btnLabel: "Hibernate"; btnAction: "hibernate"; dangerous: false }
                        ListElement { btnLabel: "Restart";   btnAction: "reboot";    dangerous: true }
                        ListElement { btnLabel: "Shut down"; btnAction: "shutdown";  dangerous: true }
                        ListElement { btnLabel: "Log out";   btnAction: "logout";    dangerous: true }
                    }

                    delegate: Item {
                        id: button
                        required property string btnAction
                        required property string btnLabel
                        required property bool dangerous
                        required property int index
                        readonly property bool selected: root.currentIndex === index
                        readonly property color tint: dangerous ? Colors.urgent : Colors.accent

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 76
                        Accessible.role: Accessible.Button
                        Accessible.name: btnLabel
                        Accessible.onPressAction: root.activate(index)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 12

                            IconImage {
                                Layout.alignment: Qt.AlignHCenter
                                source: "icons/" + (button.btnAction === "suspend" ? "moon" : button.btnAction) + ".svg"
                                sourceSize: Qt.size(24, 24)
                                color: button.selected ? button.tint : Colors.fg
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: button.btnLabel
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
