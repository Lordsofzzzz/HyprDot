// ── Wallpaper + Palette picker ─────────────────────────────────────
// Full-screen overlay. Two carousels: wallpapers (top), palettes (bottom).
// ↑↓ switch row · ←→ scroll · ↵ apply both + close · Esc close
// Toggle: hyprctl dispatch global quickshell:wallpaper  (SUPER+T)
// Backend: ~/.config/scripts/theme-apply

import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

PanelWindow {
    id: root

    // ── Interface ──────────────────────────────────────────────
    visible: false
    function close() { visible = false }

    // ── Paths ──────────────────────────────────────────────────
    readonly property string home: Quickshell.env("HOME")
    readonly property string cfgDir: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")
    readonly property string script: cfgDir + "/scripts/theme-apply"
    readonly property string wallDir: Quickshell.env("HYPRDOT_WALLPAPERS") || (home + "/Pictures/Wallpapers")

    // ── State ──────────────────────────────────────────────────
    property int row: 0               // 0 = wallpaper, 1 = palette
    property string applyError: ""
    property bool standalone: false
    signal applied()
    SystemPalette { id: systemColors }
    readonly property var preview: palList.currentItem
    readonly property color bg: preview ? preview.pbg : systemColors.window
    readonly property color fg: preview ? preview.pfg : systemColors.windowText
    readonly property color accent: preview ? preview.pacc : systemColors.highlight
    readonly property bool loading: palProc.running || wallModel.status !== FolderListModel.Ready
    property bool wallpaperRestorePending: false
    property var savedWallpaper: null

    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "wallpaper-picker"

    HyprlandFocusGrab {
        windows: [root]
        active: root.visible
        onCleared: root.close()
    }

    GlobalShortcut {
        name: "wallpaper"
        description: "Toggle wallpaper/palette picker"
        onPressed: root.visible = !root.visible
    }

    // ── Data: wallpapers ───────────────────────────────────────
    FolderListModel {
        id: wallModel
        folder: "file://" + root.wallDir
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.PNG", "*.JPG", "*.JPEG", "*.WEBP"]
        showDirs: false
        sortField: FolderListModel.Name
        onStatusChanged: if (status === FolderListModel.Ready) root.restoreWallpaper()
    }

    // ── Data: palettes (name, bg, accent) ──────────────────────
    ListModel { id: palModel }

    Process {
        id: palProc
        command: ["bash", root.script, "palettes", "--with-selection"]
        onExited: (code, status) => {
            if (code !== 0 || status !== 0)
                root.applyError = "Could not load palettes from " + root.cfgDir + "/themes"
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                root.savedWallpaper = lines.shift()
                const savedPalette = lines.shift()
                let selected = 0
                for (const line of lines) {
                    const fields = line.split("\t")
                    if (fields.length !== 4 || !fields[1] || !fields[2] || !fields[3]) continue
                    if (fields[0] === savedPalette) selected = palModel.count
                    palModel.append({ pname: fields[0], pbg: fields[1], pacc: fields[2], pfg: fields[3] })
                }
                if (palModel.count > 0) {
                    palList.currentIndex = selected
                }
                root.restoreWallpaper()
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.length > 0) print("[wallpaper] palettes:", text)
        }
    }

    Timer {
        interval: 5000
        running: root.visible && root.loading && !root.applyError
        onTriggered: {
            if (palProc.running) palProc.running = false
            root.applyError = "Check " + root.wallDir + " and " + root.cfgDir + "/themes, then reopen the picker."
        }
    }

    onVisibleChanged: {
        wallpaperRestorePending = visible
        savedWallpaper = null
        if (visible) {
            row = 0
            applyError = ""
            if (!palProc.running) {
                palModel.clear()
                palProc.running = true
            }
            keys.forceActiveFocus()
        }
    }

    Process {
        id: applyProc
        stderr: StdioCollector { id: applyStderr }
        onExited: (code, status) => {
            const message = applyStderr.text.trim()
            if (code !== 0 || status !== 0)
                root.applyError = message || "Could not apply wallpaper."
            else if (root.standalone)
                root.applied()
            else if (message.includes("Warning:"))
                root.applyError = message
            else
                root.close()
        }
    }

    // ── Actions ────────────────────────────────────────────────
    function restoreWallpaper() {
        if (!wallpaperRestorePending || savedWallpaper === null || wallModel.status !== FolderListModel.Ready)
            return
        wallpaperRestorePending = false
        let selected = wallModel.count ? 0 : -1
        for (let i = 0; i < wallModel.count; ++i) {
            if (wallModel.get(i, "filePath") === savedWallpaper) {
                selected = i
                break
            }
        }
        wallList.currentIndex = selected
    }

    function step(d) {
        if (row === 0) wallpaperRestorePending = false
        var l = row === 0 ? wallList : palList
        if (d < 0) l.decrementCurrentIndex()
        else l.incrementCurrentIndex()
    }

    function applySelection() {
        if (loading || applyProc.running || wallList.currentIndex < 0 || !preview) return
        const wallpaper = wallModel.get(wallList.currentIndex, "filePath")
        applyError = ""
        const args = ["bash", script, wallpaper, preview.pname]
        if (standalone) args.push("restore")
        applyProc.command = args
        applyProc.running = true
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
                        root.wallpaperRestorePending = false
                        wallList.currentIndex = card.index
                        if (!root.standalone) root.applySelection()
                    }
                }
            }

            // Empty state
            Text {
                anchors.centerIn: parent
                visible: wallModel.status === FolderListModel.Ready && wallModel.count === 0
                text: "No images in " + root.wallDir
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
            text: (wallList.currentItem?.hovered ? wallList.currentItem.fileName + "   " : "")
                + (wallList.currentIndex + 1) + " / " + wallModel.count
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
            model: palModel
            highlightMoveDuration: 180

            delegate: Item {
                id: pal
                required property int index
                required property string pname
                required property string pbg
                required property string pacc
                required property string pfg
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
                        color: pal.pbg
                        clip: true
                        Rectangle {
                            y: parent.height
                            width: 30
                            height: 30
                            transformOrigin: Item.TopLeft
                            rotation: -45
                            color: pal.pacc
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.color: pal.pfg
                            opacity: 0.28
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, pal.width - 42)
                        text: pal.pname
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
            text: applyProc.running ? "Applying wallpaper…" :
                  root.applyError || (root.loading ? "Loading selection…" :
                  !palModel.count ? "No palettes found in " + root.cfgDir + "/themes" :
                  root.standalone && wallModel.count ? "Apply selection  ↵" : "")
            MouseArea {
                anchors.fill: parent
                enabled: root.standalone && !root.loading && !applyProc.running
                cursorShape: Qt.PointingHandCursor
                onClicked: root.applySelection()
            }
            visible: text.length > 0
            color: root.fg
            font.family: "Inter"; font.pixelSize: Config.tinyFontSize
        }
    }
}
