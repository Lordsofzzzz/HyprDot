// ── App launcher overlay ───────────────────────────────────────────
// Centered frosted card: search box + app list.
// ↑↓ or Ctrl+J/K navigate · ↵ launch · Esc close
// Toggle: hyprctl dispatch global quickshell:launcher  (SUPER+SPACE)
// Blur comes from the Hyprland layer rule for namespace "launcher".

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl
import Quickshell
import Quickshell.Io
import "."
import "components"
import "services/calculator.mjs" as Calc
import "services/launcher.mjs" as LaunchLogic

OverlayWindow {
    id: root

    overlayId: "launcher"
    layerNamespace: "launcher"
    shortcutName: "launcher"
    shortcutDescription: "Toggle launcher"

    // ── Search ─────────────────────────────────────────────────
    property int currentIndex: 0
    readonly property int maxRows: 6
    readonly property int rowHeight: 48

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
            return apps.sort((a, b) => (a.name || "").localeCompare(b.name || ""))
        return apps
            .map(a => {
                const ns = score(a.name || "", q)
                const gs = score(a.genericName || "", q)
                return { app: a, s: Math.max(ns, gs >= 0 ? gs - 10 : -1) }
            })
            .filter(x => x.s >= 0)
            .sort((x, y) => (y.s - x.s) || ((x.app.name || "").length - (y.app.name || "").length)
                              || (x.app.name || "").localeCompare(y.app.name || ""))
            .map(x => x.app)
    }

    readonly property var calcResult: Calc.evaluate(input.text)
    readonly property var results: {
        const apps = filter(input.text)
        if (!calcResult) return apps
        return [{
            isCalc: true,
            name: calcResult.display,
            copyValue: calcResult.copyValue,
            icon: "",
        }].concat(apps)
    }

    function move(delta) {
        const n = results.length
        if (n === 0) return
        currentIndex = (currentIndex + delta + n) % n
    }

    function launch(entry) {
        if (!entry || !visible) return
        if (entry.isCalc) {
            Quickshell.clipboardText = entry.copyValue
            copyProc.exec([
                "sh", "-c",
                "command -v wl-copy >/dev/null 2>&1 && printf '%s' \"$1\" | wl-copy || true",
                "sh", entry.copyValue
            ])
            root.dismiss()
            return
        }
        const spec = LaunchLogic.buildLaunchSpec(entry)
        if (spec) {
            if (spec.workingDirectory) {
                Quickshell.execDetached({ command: spec.command, workingDirectory: spec.workingDirectory })
            } else {
                Quickshell.execDetached(spec.command)
            }
        } else {
            entry.execute()
        }
        root.dismiss()
    }

    Process {
        id: copyProc
    }

    onVisibleChanged: {
        if (visible) {
            input.text = ""
            currentIndex = 0
            list.positionViewAtBeginning()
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
        onClicked: root.dismiss()

        // ── Card ───────────────────────────────────────────────
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(480, parent.width - 24)
            height: col.implicitHeight + 48
            radius: Config.panelRadius
            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)

            MouseArea { anchors.fill: parent }   // swallow clicks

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
                spacing: 14

                // ── Search box ─────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    spacing: 16

                    IconImage {
                        source: "icons/search.svg"
                        sourceSize: Qt.size(20, 20)
                        color: Colors.dim
                    }

                    TextInput {
                        id: input
                        Accessible.name: "Search apps"
                        font.family: "Inter"
                        Layout.fillWidth: true
                        color: Colors.fg
                        font.pixelSize: Config.fontSize
                        selectionColor: Colors.accent
                        selectedTextColor: Colors.bg
                        clip: true
                        cursorDelegate: Rectangle { width: 2; color: Colors.accent }

                        Text {
                            visible: !input.displayText
                            x: 4
                            text: "Search apps"
                            color: Colors.dim
                            font: input.font
                        }

                        onTextChanged: {
                            root.currentIndex = 0
                            list.positionViewAtBeginning()
                        }

                        Keys.onEscapePressed: root.dismiss()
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

                // ── Results ────────────────────────────────────
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Math.min(count, root.maxRows)) * root.rowHeight
                    clip: true
                    interactive: count > root.maxRows
                    model: ScriptModel { values: root.results }
                    currentIndex: root.currentIndex

                    Text {
                        visible: list.count === 0
                        anchors.verticalCenter: parent.verticalCenter
                        x: 36
                        text: "No matching apps"
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                        color: Colors.dim
                    }

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.currentIndex
                        width: ListView.view.width
                        height: root.rowHeight

                        RowLayout {
                            anchors.fill: parent
                            spacing: 16

                            Item {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20

                                IconImage {
                                    visible: !!row.modelData.isCalc
                                    anchors.centerIn: parent
                                    source: "icons/calculator.svg"
                                    sourceSize: Qt.size(16, 16)
                                    color: row.selected ? Colors.accent : Colors.dim
                                    Behavior on color { ColorAnimation { duration: 100 } }
                                }

                                Image {
                                    visible: !row.modelData.isCalc
                                    anchors.fill: parent
                                    sourceSize: Qt.size(20, 20)
                                    source: row.modelData.isCalc
                                        ? ""
                                        : Quickshell.iconPath(row.modelData.icon, "application-x-executable")
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                font.family: "Inter"
                                font.pixelSize: Config.smallFontSize
                                font.weight: row.modelData.isCalc ? Font.Medium : Font.Normal
                                color: row.selected ? Colors.accent : Colors.fg
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            Text {
                                visible: !!row.modelData.isCalc && row.selected
                                text: "Copy"
                                font.family: "Inter"
                                font.pixelSize: Config.tinyFontSize
                                color: Colors.dim
                                opacity: 0.7
                            }

                            IconImage {
                                visible: row.selected
                                source: "icons/enter.svg"
                                sourceSize: Qt.size(16, 16)
                                color: Colors.accent
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.currentIndex = row.index
                            onClicked: root.launch(row.modelData)
                        }
                    }
                }
            }
        }
    }
}
