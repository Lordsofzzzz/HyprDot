// ── Wallpaper + Palette picker ─────────────────────────────────────
// Full-screen overlay. Two carousels: wallpapers (top), palettes (bottom).
// ↑↓ switch row · ←→ scroll · ↵ apply both + close · Esc close
// Toggle: hyprctl dispatch global quickshell:wallpaper  (SUPER+T)
// Backend: ThemeSelection singleton -> ~/.config/scripts/theme-apply

import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import "services"
import "components"
import "."

OverlayWindow {
    id: root

    // ── Interface ──────────────────────────────────────────────
    overlayId: "wallpaper"
    layerNamespace: "wallpaper-picker"
    shortcutName: "wallpaper"
    shortcutDescription: "Toggle wallpaper/palette picker"
    function close() { root.dismiss() }

    // ── State ──────────────────────────────────────────────────
    property int row: 0               // 0 = wallpaper, 1 = palette
    signal applied()
    SystemPalette { id: systemColors }
    readonly property var preview: ThemeSelection.palettes[palList.currentIndex] ?? null
    readonly property color bg: preview ? preview.bg : systemColors.window
    readonly property color fg: preview ? preview.fg : systemColors.windowText
    readonly property color accent: preview ? preview.accent : systemColors.highlight
    readonly property bool loading: ThemeSelection.loadingPalettes || wallModel.status !== FolderListModel.Ready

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
            if (selectedIndex >= 0) palList.currentIndex = selectedIndex
            root.restoreWallpaper()
        }
        function onApplyCompleted(outcome) {
            if (outcome === "applied") root.applied()
            else if (outcome === "close") root.close()
        }
    }

    Timer {
        interval: 5000
        running: root.visible && root.loading && !ThemeSelection.error
        onTriggered: ThemeSelection.handleLoadTimeout()
    }

    onVisibleChanged: {
        if (visible) {
            row = 0
            ThemeSelection.beginSession()
            keys.forceActiveFocus()
        } else {
            ThemeSelection.endSession()
        }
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

    function step(d) {
        if (row === 0) ThemeSelection.cancelWallpaperRestore()
        const l = row === 0 ? wallList : palList
        if (d < 0) l.decrementCurrentIndex()
        else l.incrementCurrentIndex()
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
            case Qt.Key_Escape: root.close(); break
            case Qt.Key_Up:     root.row = 0; break
            case Qt.Key_Down:   root.row = 1; break
            case Qt.Key_Left:   root.step(-1); break
            case Qt.Key_Right:  root.step(1); break
            case Qt.Key_Return:
            case Qt.Key_Enter:  root.applySelection(); break
            default: return
            }
            event.accepted = true
        }
    }

    // ── Backdrop (click outside = close) ───────────────────────
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(root.bg.r, root.bg.g, root.bg.b, Config.glassOpacity)
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    // ── Content
    Item {
        id: content
        anchors.centerIn: parent
        width: Math.min(864, parent.width - 48)
        height: wallList.height + 188

        // Row 0 header
        Text {
            y: 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Wallpaper"
            font.family: "Inter"; font.pixelSize: Config.tinyFontSize; font.weight: Font.DemiBold
            color: root.row === 0 ? root.accent : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        // ── Wallpaper carousel ─────────────────────────────────
        ListView {
            id: wallList
            y: 32
            width: parent.width
            readonly property real previewWidth: Math.min(560, width, Math.max(180, root.height - 232) * 14 / 9)
            height: Math.round(previewWidth * 9 / 14)
            orientation: ListView.Horizontal
            spacing: 12
            clip: true
            interactive: false
            model: wallModel
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (width - previewWidth) / 2
            preferredHighlightEnd: (width + previewWidth) / 2
            highlightMoveDuration: 220

            delegate: Item {
                id: card
                required property int index
                required property string fileName
                required property url fileUrl
                readonly property bool isCur: ListView.isCurrentItem

                width: isCur ? wallList.previewWidth : 64
                height: wallList.height
                opacity: isCur ? 1 : 0.55
                clip: true
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 150 } }

                Image {
                    anchors.fill: parent
                    source: card.fileUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize.width: 1120
                }

                readonly property alias hovered: wallMouse.containsMouse

                MouseArea {
                    id: wallMouse
                    hoverEnabled: true
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.row = 0
                        ThemeSelection.cancelWallpaperRestore()
                        wallList.currentIndex = card.index
                        if (!root.standalone) root.applySelection()
                    }
                }
            }

            // Empty state
            Text {
                anchors.centerIn: parent
                visible: wallModel.status === FolderListModel.Ready && wallModel.count === 0
                text: "No images in " + ThemeSelection.wallDir
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.4)
                font.family: "Inter"; font.pixelSize: Config.smallFontSize
            }
        }

        Text {
            anchors.top: wallList.bottom
            anchors.topMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            width: wallList.previewWidth
            horizontalAlignment: Text.AlignHCenter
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
            color: root.fg
        }

        Text {
            id: paletteHeader
            anchors.top: wallList.bottom
            anchors.topMargin: 56
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Palette"
            font.family: "Inter"; font.pixelSize: Config.tinyFontSize; font.weight: Font.DemiBold
            color: root.row === 1 ? root.accent : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        ListView {
            id: palList
            anchors.top: paletteHeader.bottom
            anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int slotWidth: 132
            width: Math.min(content.width, count * slotWidth)
            height: 48
            orientation: ListView.Horizontal
            clip: true
            interactive: false
            model: ThemeSelection.palettes
            highlightMoveDuration: 180

            delegate: Item {
                id: pal
                required property int index
                required property var modelData
                readonly property bool isCur: ListView.isCurrentItem
                width: palList.slotWidth
                height: palList.height

                Row {
                    id: paletteContent
                    anchors.centerIn: parent
                    spacing: 10

                    Rectangle {
                        width: 20
                        height: 20
                        color: pal.modelData.bg
                        clip: true
                        Rectangle {
                            y: parent.height
                            width: 30
                            height: 30
                            transformOrigin: Item.TopLeft
                            rotation: -45
                            color: pal.modelData.accent
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.color: pal.modelData.fg
                            opacity: 0.28
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, pal.width - 42)
                        text: pal.modelData.name
                        elide: Text.ElideRight
                        color: pal.isCur || paletteMouse.containsMouse ? root.accent : root.fg
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    anchors.left: paletteContent.left
                    anchors.right: paletteContent.right
                    visible: pal.isCur
                    height: 2
                    color: root.accent
                }

                MouseArea {
                    id: paletteMouse
                    hoverEnabled: true
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.row = 1
                        palList.currentIndex = pal.index
                        if (!root.standalone) root.applySelection()
                    }
                }
            }
        }

        // Apply status
        Text {
            anchors.top: palList.bottom
            anchors.topMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: ThemeSelection.formatStatus(wallModel.status === FolderListModel.Ready, wallModel.count, root.standalone)
            MouseArea {
                anchors.fill: parent
                enabled: root.standalone && !root.loading && !ThemeSelection.applying
                cursorShape: Qt.PointingHandCursor
                onClicked: root.applySelection()
            }
            visible: text.length > 0
            color: root.fg
            font.family: "Inter"; font.pixelSize: Config.tinyFontSize
        }
    }
}
