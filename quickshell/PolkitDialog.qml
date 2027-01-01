// ── Polkit authentication overlay ──────────────────────────────────
// Native Quickshell.Services.Polkit agent styled to match HyprDot's
// borderless frosted glass cards.
// Enter submit · Tab cycle identity · Esc cancel
// Blur comes from the Hyprland layer rule for namespace "polkit".

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import "."
import "services"
import "services/polkit.mjs" as Logic

Scope {
    id: root

    PolkitAgent {
        id: agent
        path: "/org/hyprdot/PolkitAgent"
    }

    property bool submitting: false
    property bool revealPassword: false
    readonly property var flow: agent.flow
    readonly property var status: Logic.resolveStatus(flow, submitting)
    readonly property bool submitReady: Logic.canSubmit(flow, submitting)
    readonly property bool canCycleIdentity: !!(flow && flow.identities && flow.identities.length > 1)

    function submit() {
        if (!submitReady) return
        const value = input.text
        submitting = true
        input.text = ""
        flow.submit(value)
    }

    function cancel() {
        input.text = ""
        submitting = false
        revealPassword = false
        if (flow && !flow.isCompleted && !flow.isCancelled) {
            flow.cancelAuthenticationRequest()
        }
    }

    function cycleIdentity(delta) {
        if (!canCycleIdentity) return
        const idx = Logic.nextIdentityIndex(flow.identities, flow.selectedIdentity, delta)
        flow.selectedIdentity = flow.identities[idx]
    }

    Connections {
        target: agent
        function onAuthenticationRequestStarted() {
            OverlayController.close("")
            const s = OverlayController.resolveScreen(null)
            if (s) window.screen = s
            input.text = ""
            root.submitting = false
            root.revealPassword = false
            Qt.callLater(() => input.forceActiveFocus())
        }
    }

    Connections {
        target: root.flow
        enabled: root.flow !== null
        function onIsResponseRequiredChanged() {
            if (root.flow && root.flow.isResponseRequired) {
                root.submitting = false
                Qt.callLater(() => input.forceActiveFocus())
            }
        }
        function onAuthenticationFailed() {
            root.submitting = false
            input.text = ""
            Qt.callLater(() => input.forceActiveFocus())
        }
        function onAuthenticationSucceeded() {
            input.text = ""
            root.submitting = false
            root.revealPassword = false
        }
        function onAuthenticationRequestCancelled() {
            input.text = ""
            root.submitting = false
            root.revealPassword = false
        }
    }

    PanelWindow {
        id: window

        visible: agent.isActive && root.flow !== null
        exclusiveZone: -1
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "polkit"

        HyprlandFocusGrab {
            windows: [window]
            active: window.visible
        }

        // ── Centered glass card ────────────────────────────────
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(480, parent.width - 24)
            height: col.implicitHeight + 48
            radius: Config.panelRadius
            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)

            ColumnLayout {
                id: col
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    topMargin: 24
                    leftMargin: 32
                    rightMargin: 32
                }
                spacing: 12

                // ── Action caption row ─────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Text {
                        Layout.fillWidth: true
                        text: Logic.formatActionMessage(root.flow ? root.flow.message : "")
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                        color: Colors.dim
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                    }

                    Text {
                        visible: root.canCycleIdentity && text !== ""
                        text: Logic.formatIdentityLabel(root.flow ? root.flow.selectedIdentity : null)
                        font.family: "Inter"
                        font.pixelSize: Config.tinyFontSize
                        color: identityArea.containsMouse ? Colors.accent : Colors.dim
                        opacity: identityArea.containsMouse ? 1.0 : 0.72
                        textFormat: Text.PlainText
                        Behavior on color { ColorAnimation { duration: 100 } }
                        Behavior on opacity { NumberAnimation { duration: 100 } }

                        MouseArea {
                            id: identityArea
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cycleIdentity(1)
                        }
                    }
                }

                // ── Password input row (exact Launcher grammar) ─
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    spacing: 16

                    IconImage {
                        source: "icons/lock.svg"
                        sourceSize: Qt.size(20, 20)
                        color: root.status.isError ? Colors.urgent : Colors.accent
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    TextInput {
                        id: input
                        Accessible.name: Logic.formatPromptPlaceholder(root.flow ? root.flow.inputPrompt : "")
                        Layout.fillWidth: true
                        font.family: "Inter"
                        font.pixelSize: Config.fontSize
                        color: Colors.fg
                        selectionColor: Colors.accent
                        selectedTextColor: Colors.bg
                        clip: true
                        enabled: !root.submitting
                        echoMode: Logic.shouldMaskInput(root.flow ? root.flow.responseVisible : false, root.revealPassword)
                                  ? TextInput.Password
                                  : TextInput.Normal
                        passwordCharacter: "•"
                        cursorDelegate: Rectangle { width: 2; color: Colors.accent }

                        Text {
                            visible: !input.displayText
                            x: 4
                            text: Logic.formatPromptPlaceholder(root.flow ? root.flow.inputPrompt : "")
                            color: Colors.dim
                            font: input.font
                        }

                        Keys.onEscapePressed: root.cancel()
                        Keys.onReturnPressed: root.submit()
                        Keys.onEnterPressed: root.submit()
                        Keys.onTabPressed: root.cycleIdentity(1)
                        Keys.onBacktabPressed: root.cycleIdentity(-1)
                    }

                    Item {
                        visible: root.flow !== null && !root.flow.responseVisible
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18

                        IconImage {
                            anchors.centerIn: parent
                            source: root.revealPassword ? "icons/eye-off.svg" : "icons/eye.svg"
                            sourceSize: Qt.size(16, 16)
                            color: revealArea.containsMouse ? Colors.fg : Colors.dim
                            opacity: revealArea.containsMouse ? 1.0 : 0.72
                            Behavior on color { ColorAnimation { duration: 100 } }
                            Behavior on opacity { NumberAnimation { duration: 100 } }
                        }

                        MouseArea {
                            id: revealArea
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.revealPassword = !root.revealPassword
                        }
                    }

                    Item {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18

                        IconImage {
                            anchors.centerIn: parent
                            source: "icons/enter.svg"
                            sourceSize: Qt.size(16, 16)
                            color: Colors.accent
                            opacity: root.submitReady ? (submitGlyphArea.containsMouse ? 1.0 : 0.88) : 0.35
                            Behavior on opacity { NumberAnimation { duration: 100 } }
                        }

                        MouseArea {
                            id: submitGlyphArea
                            anchors.fill: parent
                            anchors.margins: -6
                            enabled: root.submitReady
                            hoverEnabled: true
                            cursorShape: root.submitReady ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.submit()
                        }
                    }
                }

                // ── Status line ────────────────────────────────
                Text {
                    Layout.fillWidth: true
                    visible: root.status.text !== ""
                    text: root.status.text
                    font.family: "Inter"
                    font.pixelSize: Config.tinyFontSize
                    color: root.status.isError ? Colors.urgent : Colors.dim
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
