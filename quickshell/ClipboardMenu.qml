// ── Clipboard history overlay ──────────────────────────────────────
// Centered frosted card: search box + clipboard history list.
// ↑↓ or Ctrl+J/K navigate · ↵ copy & close · Del remove · Esc close
// Toggle: hyprctl dispatch global quickshell:clipboard  (SUPER+C)
// Blur comes from the Hyprland layer rule for namespace "clipboard".

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl
import Quickshell
import "."
import "components"
import "services/clipboard.mjs" as Logic

OverlayWindow {
    id: root

    overlayId: "clipboard"
    layerNamespace: "clipboard"
    shortcutName: "clipboard"
    shortcutDescription: "Toggle clipboard history"

    Loader {
        id: clipboardLoader
        source: Qt.resolvedUrl("services/Clipboard.qml")
    }

    readonly property var clipboard: clipboardLoader.item

    property int currentIndex: 0
    property int thumbVersion: 0
    readonly property int maxRows: 6
    readonly property int rowHeight: 48

    readonly property var results: {
        if (!clipboard) return []
        // Explicit dependency on clipboard.entries so filter re-evaluates on refresh/delete.
        const _entries = clipboard.entries
        return clipboard.filter(input.text)
    }

    onResultsChanged: {
        currentIndex = Logic.clampSelection(currentIndex, results.length)
    }

    function move(delta) {
        currentIndex = Logic.nextSelection(currentIndex, delta, results.length)
    }

    function select(entry) {
        if (!entry || !visible || !clipboard) return
        clipboard.copy(entry)
        root.dismiss()
    }

    function removeAt(entry) {
        if (!entry || !visible || !clipboard) return
        clipboard.remove(entry)
    }

    function iconForKind(kind) {
        if (kind === "url") return "icons/link.svg"
        if (kind === "code") return "icons/code.svg"
        if (kind === "image") return "icons/image.svg"
        return "icons/text.svg"
    }

    onVisibleChanged: {
        if (visible) {
            input.text = ""
            currentIndex = 0
            list.positionViewAtBeginning()
            if (clipboard) clipboard.refresh()
            input.forceActiveFocus()
        }
    }

    Connections {
        target: root
        function onCurrentIndexChanged() {
            list.positionViewAtIndex(root.currentIndex, ListView.Contain)
        }
    }

    Connections {
        target: root.clipboard
        enabled: root.clipboard !== null
        function onThumbnailsUpdated() {
            root.thumbVersion++
        }
    }

    // ── Click-outside backdrop ─────────────────────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: root.dismiss()

        // ── Card ───────────────────────────────────────────────
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(520, parent.width - 24)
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
                        source: "icons/clipboard.svg"
                        sourceSize: Qt.size(20, 20)
                        color: Colors.dim
                    }

                    TextInput {
                        id: input
                        Accessible.name: "Search clipboard"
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
                            text: "Search clipboard"
                            color: Colors.dim
                            font: input.font
                        }

                        onTextChanged: {
                            root.currentIndex = 0
                            list.positionViewAtBeginning()
                        }

                        onActiveFocusChanged: {
                            if (activeFocus && root.visible && root.clipboard && !root.clipboard.hasCliphist)
                                root.clipboard.refresh()
                        }

                        Keys.onEscapePressed: root.dismiss()
                        Keys.onDownPressed: root.move(1)
                        Keys.onUpPressed: root.move(-1)
                        Keys.onTabPressed: root.move(1)
                        Keys.onBacktabPressed: root.move(-1)
                        Keys.onReturnPressed: root.select(root.results[root.currentIndex])
                        Keys.onEnterPressed: root.select(root.results[root.currentIndex])
                        Keys.onDeletePressed: root.removeAt(root.results[root.currentIndex])
                        Keys.onPressed: function(e) {
                            if (e.modifiers & Qt.ControlModifier) {
                                if (e.key === Qt.Key_J) { root.move(1); e.accepted = true }
                                else if (e.key === Qt.Key_K) { root.move(-1); e.accepted = true }
                                else if (e.key === Qt.Key_D) { root.removeAt(root.results[root.currentIndex]); e.accepted = true }
                            } else if ((e.modifiers & Qt.ShiftModifier) && e.key === Qt.Key_Backspace) {
                                root.removeAt(root.results[root.currentIndex])
                                e.accepted = true
                            }
                        }
                    }

                    Text {
                        id: clearBtn
                        visible: root.clipboard !== null && root.clipboard.entries.length > 0
                        text: "Clear"
                        font.family: "Inter"
                        font.pixelSize: Config.tinyFontSize
                        color: clearArea.containsMouse ? Colors.urgent : Colors.dim
                        opacity: clearArea.containsMouse ? 1.0 : 0.65
                        Behavior on color { ColorAnimation { duration: 100 } }
                        Behavior on opacity { NumberAnimation { duration: 100 } }

                        MouseArea {
                            id: clearArea
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.clipboard) root.clipboard.clear()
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

                    Column {
                        visible: list.count === 0
                        anchors.verticalCenter: parent.verticalCenter
                        x: 36
                        spacing: 2

                        Text {
                            text: input.text.trim() !== ""
                                  ? "No matching clips"
                                  : (root.clipboard && root.clipboard.loading ? "Loading clipboard…" : "Clipboard is empty")
                            font.family: "Inter"
                            font.pixelSize: Config.smallFontSize
                            color: Colors.dim
                        }

                        Text {
                            visible: input.text.trim() === "" && root.clipboard !== null && !root.clipboard.hasCliphist && !root.clipboard.loading
                            text: "Install cliphist + wl-clipboard for full history"
                            font.family: "Inter"
                            font.pixelSize: Config.tinyFontSize
                            color: Colors.dim
                            opacity: 0.65
                        }
                    }

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.currentIndex
                        readonly property string thumbSource: {
                            const _v = root.thumbVersion
                            return root.clipboard ? root.clipboard.thumbnailUrl(row.modelData) : ""
                        }
                        width: ListView.view.width
                        height: root.rowHeight

                        Component.onCompleted: {
                            if (root.clipboard && row.modelData && row.modelData.isImage)
                                root.clipboard.ensureThumbnail(row.modelData)
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: root.currentIndex = row.index
                            onClicked: root.select(row.modelData)
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 16

                            // Leading indicator (aligned to 20px column matching top icon)
                            Item {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20

                                Rectangle {
                                    visible: row.modelData.kind === "color"
                                    anchors.centerIn: parent
                                    width: 14
                                    height: 14
                                    radius: 7
                                    color: row.modelData.hex || "transparent"
                                }

                                Rectangle {
                                    visible: row.modelData.isImage && row.thumbSource !== ""
                                    anchors.centerIn: parent
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: "transparent"
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: row.thumbSource
                                        fillMode: Image.PreserveAspectCrop
                                        sourceSize: Qt.size(40, 40)
                                        asynchronous: true
                                    }
                                }

                                IconImage {
                                    visible: row.modelData.kind !== "color" && !(row.modelData.isImage && row.thumbSource !== "")
                                    anchors.centerIn: parent
                                    source: root.iconForKind(row.modelData.kind)
                                    sourceSize: Qt.size(16, 16)
                                    color: row.selected ? Colors.accent : Colors.dim
                                    opacity: row.selected ? 1.0 : 0.72
                                    Behavior on color { ColorAnimation { duration: 100 } }
                                    Behavior on opacity { NumberAnimation { duration: 100 } }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: row.modelData.preview || ""
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    font.family: row.modelData.kind === "code" || row.modelData.kind === "color" ? "JetBrains Mono" : "Inter"
                                    font.pixelSize: row.modelData.kind === "code" || row.modelData.kind === "color" ? Config.smallFontSize - 1 : Config.smallFontSize
                                    color: row.selected ? Colors.accent : Colors.fg
                                    Behavior on color { ColorAnimation { duration: 100 } }
                                }

                                Text {
                                    visible: (row.modelData.meta || "") !== ""
                                    Layout.fillWidth: true
                                    text: row.modelData.meta || ""
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    font.family: "Inter"
                                    font.pixelSize: Config.tinyFontSize - 1
                                    color: Colors.dim
                                    opacity: 0.65
                                }
                            }

                            Item {
                                visible: row.selected
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16

                                IconImage {
                                    anchors.centerIn: parent
                                    source: "icons/close.svg"
                                    sourceSize: Qt.size(13, 13)
                                    color: deleteArea.containsMouse ? Colors.urgent : Colors.dim
                                    opacity: deleteArea.containsMouse ? 1.0 : 0.72
                                    Behavior on color { ColorAnimation { duration: 100 } }
                                    Behavior on opacity { NumberAnimation { duration: 100 } }
                                }

                                MouseArea {
                                    id: deleteArea
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.removeAt(row.modelData)
                                }
                            }

                            IconImage {
                                visible: row.selected
                                source: "icons/enter.svg"
                                sourceSize: Qt.size(16, 16)
                                color: Colors.accent
                            }
                        }
                    }
                }
            }
        }
    }
}
