// ── App launcher overlay ───────────────────────────────────────────
// Centered frosted card: search box + app list.
// ↑↓ or Ctrl+J/K navigate · ↵ launch · Esc close
// Toggle: hyprctl dispatch global quickshell:launcher  (SUPER+SPACE)
// Blur comes from the Hyprland layer rule for namespace "launcher".

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

PanelWindow {
    id: root

    // ── Interface (same contract as PowerMenu) ─────────────────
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
    WlrLayershell.namespace: "launcher"

    HyprlandFocusGrab {
        windows: [root]
        active: root.visible
        onCleared: root.requestClose()
    }

    GlobalShortcut {
        name: "launcher"
        description: "Toggle launcher"
        onPressed: root.toggle()
    }

    // ── Animation state (same fade-out as PowerMenu) ───────────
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

    // ── Search ─────────────────────────────────────────────────
    property int currentIndex: 0
    readonly property int maxRows: 6
    readonly property int rowHeight: 44

    function score(name, q) {
        const n = name.toLowerCase()
        if (n.startsWith(q)) return 100
        const w = n.indexOf(" " + q)
        if (w >= 0) return 80
        const i = n.indexOf(q)
        if (i >= 0) return 60
        let p = 0
        for (let c = 0; c < n.length && p < q.length; c++)
            if (n[c] === q[p]) p++
        return p === q.length ? 20 : -1
    }

    function filter(text) {
        const q = text.trim().toLowerCase()
        const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay)
        if (q === "")
            return apps.sort((a, b) => a.name.localeCompare(b.name))
        return apps
            .map(a => ({ app: a, s: Math.max(score(a.name, q), score(a.genericName || "", q) - 10) }))
            .filter(x => x.s >= 0)
            .sort((x, y) => (y.s - x.s) || (x.app.name.length - y.app.name.length)
                              || x.app.name.localeCompare(y.app.name))
            .map(x => x.app)
    }

    readonly property var results: filter(input.text)

    function move(delta) {
        const n = results.length
        if (n === 0) return
        currentIndex = (currentIndex + delta + n) % n
    }

    function launch(entry) {
        if (!entry || closing) return
        entry.execute()
        root.requestClose()
    }

    onVisibleChanged: {
        if (visible) {
            contentItem.opacity = 1
            input.text = ""
            currentIndex = 0
            input.forceActiveFocus()
        }
    }

    Connections {
        target: root
        function onCurrentIndexChanged() {
            list.positionViewAtIndex(root.currentIndex, ListView.Contain)
        }
    }

    // ── Click-outside backdrop ─────────────────────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: root.requestClose()

        // ── Card ───────────────────────────────────────────────
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(480, parent.width - 24)
            height: col.implicitHeight + 28
            radius: Config.panelRadius
            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.glassOpacity)
            border.width: 1
            border.color: Config.glassBorder

            MouseArea { anchors.fill: parent }   // swallow clicks

            ColumnLayout {
                id: col
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 14
                }
                spacing: 8

                // ── Search box ─────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 50
                    radius: 8
                    color: Config.surface

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: "\uE30C"   // Phosphor magnifying-glass
                            font.family: "Phosphor-Fill"
                            font.pixelSize: 16
                            color: Colors.dim
                        }

                        TextInput {
                            id: input
                            Layout.fillWidth: true
                            color: Colors.fg
                            font.pixelSize: Config.fontSize
                            selectionColor: Colors.accent
                            clip: true
                            cursorDelegate: Rectangle { width: 2; color: Colors.accent }

                            Text {
                                visible: input.text === ""
                                text: "Search"
                                color: Colors.dim
                                font: input.font
                            }

                            onTextChanged: root.currentIndex = 0

                            Keys.onEscapePressed: root.requestClose()
                            Keys.onDownPressed: root.move(1)
                            Keys.onUpPressed: root.move(-1)
                            Keys.onTabPressed: root.move(1)
                            Keys.onBacktabPressed: root.move(-1)
                            Keys.onReturnPressed: root.launch(root.results[root.currentIndex])
                            Keys.onEnterPressed: root.launch(root.results[root.currentIndex])
                            Keys.onPressed: function(e) {
                                if (e.modifiers & Qt.ControlModifier) {
                                    if (e.key === Qt.Key_J) { root.move(1); e.accepted = true }
                                    else if (e.key === Qt.Key_K) { root.move(-1); e.accepted = true }
                                }
                            }
                        }
                    }
                }

                // ── Results ────────────────────────────────────
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Math.min(count, root.maxRows)) * (root.rowHeight + spacing) - spacing
                    clip: true
                    spacing: 2
                    interactive: count > root.maxRows
                    model: ScriptModel { values: root.results }
                    currentIndex: root.currentIndex

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.currentIndex

                        width: ListView.view.width
                        height: root.rowHeight
                        radius: 6
                        color: selected
                               ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                               : "transparent"
                        Behavior on color { ColorAnimation { duration: 100 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 12

                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 6
                                color: Config.surface

                                Image {
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    sourceSize: Qt.size(24, 24)
                                    smooth: true
                                    source: Quickshell.iconPath(row.modelData.icon, "application-x-executable")
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                elide: Text.ElideRight
                                font.pixelSize: Config.fontSize
                                color: row.selected ? Colors.fg : Colors.dim
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            Text {
                                visible: row.selected
                                text: "\u21B5"
                                font.pixelSize: Config.tinyFontSize
                                color: Colors.dim
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: root.currentIndex = row.index
                            onClicked: root.launch(row.modelData)
                        }
                    }
                }

                Text {
                    visible: list.count === 0
                    Layout.alignment: Qt.AlignHCenter
                    text: "No matches"
                    font.pixelSize: Config.fontSize
                    color: Colors.dim
                }

                // ── Hint line ──────────────────────────────────
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "↑↓ navigate   ↵ launch   esc close"
                    font.pixelSize: Config.tinyFontSize
                    color: Colors.dim
                }
            }
        }
    }
}
