// ── Shared Wallpaper + Palette strip UI ────────────────────────────
// Used by WallpaperDrawer (top-bar-fused inside Bar.qml) and
// WallpaperPicker (standalone first-login picker.qml).

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import "../services"
import ".."

Item {
    id: root

    property bool standalone: false
    property int row: 0               // 0 = wallpaper, 1 = palette
    property int palIndex: Math.max(0, ThemeSelection.selectedPaletteIndex)
    property double _lastWheelMs: 0

    signal closeRequested()
    signal applied()

    SystemPalette { id: systemColors }
    readonly property var preview: ThemeSelection.palettes[palIndex] ?? null
    readonly property color bg: preview ? preview.bg : (root.standalone ? systemColors.window : Colors.bg)
    readonly property color fg: preview ? preview.fg : (root.standalone ? systemColors.windowText : Colors.fg)
    readonly property color accent: preview ? preview.accent : (root.standalone ? systemColors.highlight : Colors.accent)
    readonly property bool loading: ThemeSelection.loadingPalettes || wallModel.status !== FolderListModel.Ready

    readonly property int thumbW: 132
    readonly property int thumbH: 74

    implicitWidth: 760
    implicitHeight: stripCol.implicitHeight + 28

    function prepareOpen() {
        row = 0
        ThemeSelection.beginSession()
        keys.forceActiveFocus()
    }

    function endSession() {
        ThemeSelection.endSession()
    }

    // ── Data: wallpapers ───────────────────────────────────────
    FolderListModel {
        id: wallModel
        folder: "file://" + ThemeSelection.wallDir
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.PNG", "*.JPG", "*.JPEG", "*.WEBP"]
        showDirs: false
        sortField: FolderListModel.Name
        onStatusChanged: if (status === FolderListModel.Ready) root.restoreWallpaper()
    }

    Connections {
        target: ThemeSelection
        function onPalettesLoaded(selectedIndex) {
            if (selectedIndex >= 0) root.palIndex = selectedIndex
            root.restoreWallpaper()
        }
        function onApplyCompleted(outcome) {
            if (outcome === "applied") root.applied()
            else if (outcome === "close") root.closeRequested()
        }
    }

    Timer {
        interval: 5000
        running: root.visible && root.loading && !ThemeSelection.error
        onTriggered: ThemeSelection.handleLoadTimeout()
    }

    // ── Actions ────────────────────────────────────────────────
    function restoreWallpaper() {
        const paths = []
        for (let i = 0; i < wallModel.count; ++i) {
            paths.push(wallModel.get(i, "filePath"))
        }
        const res = ThemeSelection.tryRestoreWallpaper(paths, wallModel.status === FolderListModel.Ready)
        if (res.resolved) wallList.currentIndex = res.index
    }

    function step(delta) {
        if (row === 0) {
            const count = wallModel.count
            if (count <= 0) return
            ThemeSelection.cancelWallpaperRestore()
            wallList.currentIndex = ((wallList.currentIndex + delta) % count + count) % count
        } else {
            const count = ThemeSelection.palettes.length
            if (count <= 0) return
            root.palIndex = ((root.palIndex + delta) % count + count) % count
        }
    }

    function applySelection() {
        if (loading || ThemeSelection.applying || wallList.currentIndex < 0 || !preview) return
        ThemeSelection.apply(wallModel.get(wallList.currentIndex, "filePath"), preview.name, standalone)
    }

    // ── Keyboard ───────────────────────────────────────────────
    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Escape:  root.closeRequested(); break
            case Qt.Key_Up:      root.row = 0; break
            case Qt.Key_Down:    root.row = 1; break
            case Qt.Key_Tab:
            case Qt.Key_Backtab: root.row = root.row === 0 ? 1 : 0; break
            case Qt.Key_Left:    root.step(-1); break
            case Qt.Key_Right:   root.step(1); break
            case Qt.Key_Space:
            case Qt.Key_Return:
            case Qt.Key_Enter:   root.applySelection(); break
            default: return
            }
            event.accepted = true
        }
    }

    WheelHandler {
        onWheel: event => {
            const now = Date.now()
            if (now - root._lastWheelMs < 75) return
            const dx = event.angleDelta.x
            const dy = event.angleDelta.y
            const delta = Math.abs(dx) > Math.abs(dy) ? dx : dy
            if (Math.abs(delta) < 10) return
            root._lastWheelMs = now
            root.row = 0
            root.step(delta > 0 ? -1 : 1)
        }
    }

    ColumnLayout {
        id: stripCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: 24
            rightMargin: 24
            topMargin: 14
        }
        spacing: 12

        // ── Row 0: Rounded 16:9 thumbnail filmstrip ────────────
        ListView {
            id: wallList
            Layout.fillWidth: true
            Layout.preferredHeight: 84
            orientation: ListView.Horizontal
            spacing: 12
            clip: true
            interactive: false
            model: wallModel
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (width - root.thumbW) / 2
            preferredHighlightEnd: (width + root.thumbW) / 2
            highlightMoveDuration: 180

            delegate: Item {
                id: card
                required property int index
                required property string fileName
                required property url fileUrl
                readonly property bool isCur: ListView.isCurrentItem
                readonly property alias hovered: wallMouse.containsMouse

                width: root.thumbW
                height: 84

                Item {
                    width: root.thumbW
                    height: root.thumbH
                    opacity: card.isCur ? 1.0 : (wallMouse.containsMouse ? 0.85 : 0.52)
                    Behavior on opacity { NumberAnimation { duration: 130 } }

                    Rectangle {
                        anchors.fill: parent
                        radius: 9
                        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.06)
                        visible: thumbImg.status !== Image.Ready
                    }

                    Image {
                        id: thumbImg
                        anchors.fill: parent
                        source: card.fileUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        sourceSize: Qt.size(320, 180)
                        visible: false
                    }

                    Rectangle {
                        id: thumbMask
                        anchors.fill: parent
                        radius: 9
                        layer.enabled: true
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: parent
                        visible: thumbImg.status === Image.Ready
                        source: thumbImg
                        maskEnabled: true
                        maskSource: thumbMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: 18
                    height: 2
                    radius: 1
                    visible: card.isCur
                    color: root.accent
                    opacity: root.row === 0 ? 1.0 : 0.35
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on opacity { NumberAnimation { duration: 130 } }
                }

                MouseArea {
                    id: wallMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.row = 0
                        ThemeSelection.cancelWallpaperRestore()
                        wallList.currentIndex = card.index
                    }
                    onDoubleClicked: {
                        root.row = 0
                        ThemeSelection.cancelWallpaperRestore()
                        wallList.currentIndex = card.index
                        root.applySelection()
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: wallModel.status === FolderListModel.Ready && wallModel.count === 0
                text: "No images in " + ThemeSelection.wallDir
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.5)
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
            }
        }

        // ── Row 1: Centered morphing palette dots + right counter
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 24

            Row {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: ThemeSelection.palettes

                    delegate: Item {
                        id: palItem
                        required property int index
                        required property var modelData
                        readonly property bool isCur: index === root.palIndex
                        readonly property bool showName: isCur || palMouse.containsMouse

                        width: swatchRow.implicitWidth
                        height: 22

                        Row {
                            id: swatchRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: palItem.isCur ? 18 : 7
                                height: 7
                                radius: 3.5
                                color: palItem.modelData.accent
                                opacity: palItem.isCur ? 1.0 : (palMouse.containsMouse ? 0.92 : 0.55)
                                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                            }

                            Text {
                                visible: palItem.showName
                                anchors.verticalCenter: parent.verticalCenter
                                text: palItem.modelData.name
                                font.family: "Inter"
                                font.pixelSize: Config.tinyFontSize
                                font.weight: palItem.isCur ? Font.Medium : Font.Normal
                                color: palItem.isCur ? root.accent : palItem.modelData.accent
                                opacity: palItem.isCur ? (root.row === 1 ? 1.0 : 0.72) : 0.88
                                Behavior on color { ColorAnimation { duration: 180 } }
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                            }
                        }

                        MouseArea {
                            id: palMouse
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.row = 1
                                root.palIndex = palItem.index
                            }
                            onDoubleClicked: {
                                root.row = 1
                                root.palIndex = palItem.index
                                root.applySelection()
                            }
                        }
                    }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 160)
                horizontalAlignment: Text.AlignRight
                visible: wallList.currentIndex >= 0
                text: ThemeSelection.formatCounter(
                    wallList.currentIndex,
                    wallModel.count,
                    !!wallList.currentItem?.hovered,
                    wallList.currentItem?.fileName ?? ""
                )
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                font.family: "Inter"
                font.pixelSize: Config.tinyFontSize
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.65)
            }
        }

        // ── Optional status / error line ───────────────────────
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: ThemeSelection.formatStatus(wallModel.status === FolderListModel.Ready, wallModel.count, root.standalone)
            visible: text.length > 0 && !ThemeSelection.applying
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.78)
            font.family: "Inter"
            font.pixelSize: Config.tinyFontSize - 1

            MouseArea {
                anchors.fill: parent
                enabled: root.standalone && !root.loading && !ThemeSelection.applying
                cursorShape: Qt.PointingHandCursor
                onClicked: root.applySelection()
            }
        }
    }
}
