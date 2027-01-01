// ── Top-bar-fused Wallpaper + Palette drawer ───────────────────────
// Mirrors QuickSettingsDrawer.qml: one continuous T-shaped Shape inside
// Bar.qml so Hyprland blurs bar + fillets + strip in a single pass with
// zero seam or shadow between them.

import QtQuick
import QtQuick.Shapes
import Quickshell
import "../services"
import ".."

FocusScope {
    id: root

    property var screen: null
    property int barH: Config.barHeight + Config.barOuterMargin

    readonly property int concaveRadius: 24
    readonly property int bottomRadius: 20
    readonly property int bodyWidth: Math.min(760, Math.max(580, (root.screen?.width ?? 1920) - 2 * concaveRadius - 24))
    readonly property int targetDrawerHeight: contentLoader.item ? contentLoader.item.implicitHeight : 146
    readonly property bool isDrawerScreen: ThemeSelection.pickerScreen
        ? ThemeSelection.pickerScreen === root.screen
        : root.screen === Quickshell.screens[0]
    readonly property bool openRequested: ThemeSelection.pickerOpen && isDrawerScreen
    readonly property bool active: _active
    readonly property bool glassVisible: unifiedGlass.visible
    readonly property color glassBg: contentLoader.item ? contentLoader.item.bg : Colors.bg

    property bool _active: false
    property real reveal: 0.0

    NumberAnimation {
        id: openAnim
        target: root
        property: "reveal"
        to: 1.0
        duration: 240
        easing.type: Easing.OutQuint
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "reveal"
        to: 0.0
        duration: 160
        easing.type: Easing.InCubic
        onFinished: {
            if (!root.openRequested) {
                if (contentLoader.item) contentLoader.item.endSession()
                root._active = false
            }
        }
    }

    onOpenRequestedChanged: {
        if (openRequested) {
            closeAnim.stop()
            const wasActive = _active
            _active = true
            if (wasActive && contentLoader.item) {
                contentLoader.item.prepareOpen()
            }
            openAnim.restart()
        } else {
            openAnim.stop()
            if (_active) closeAnim.restart()
        }
    }

    // One continuous T-shaped surface so Hyprland blurs bar + fillets + strip in a single pass.
    Shape {
        id: unifiedGlass
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        readonly property real w: root.width
        readonly property real animH: Math.round(root.targetDrawerHeight * root.reveal)
        readonly property real r: Math.min(root.concaveRadius, animH * 0.5)
        readonly property real b: Math.min(root.bottomRadius, animH * 0.5)
        readonly property real drawerX: Math.round((w - root.bodyWidth) / 2)
        readonly property real drawerRight: drawerX + root.bodyWidth
        readonly property real totalH: root.barH + animH

        visible: root._active && animH >= 2

        ShapePath {
            fillColor: Qt.rgba(root.glassBg.r, root.glassBg.g, root.glassBg.b, Config.barOpacity)
            strokeWidth: 0
            strokeColor: "transparent"

            Behavior on fillColor {
                enabled: root._active && root.reveal >= 0.98 && contentLoader.status === Loader.Ready
                ColorAnimation { duration: 180 }
            }

            startX: 0; startY: 0
            PathLine { x: unifiedGlass.w; y: 0 }
            PathLine { x: unifiedGlass.w; y: root.barH }
            PathLine { x: unifiedGlass.drawerRight + unifiedGlass.r; y: root.barH }
            PathArc {
                x: unifiedGlass.drawerRight; y: root.barH + unifiedGlass.r
                radiusX: unifiedGlass.r; radiusY: unifiedGlass.r
                direction: PathArc.Counterclockwise
            }
            PathLine { x: unifiedGlass.drawerRight; y: unifiedGlass.totalH - unifiedGlass.b }
            PathArc {
                x: unifiedGlass.drawerRight - unifiedGlass.b; y: unifiedGlass.totalH
                radiusX: unifiedGlass.b; radiusY: unifiedGlass.b
                direction: PathArc.Clockwise
            }
            PathLine { x: unifiedGlass.drawerX + unifiedGlass.b; y: unifiedGlass.totalH }
            PathArc {
                x: unifiedGlass.drawerX; y: unifiedGlass.totalH - unifiedGlass.b
                radiusX: unifiedGlass.b; radiusY: unifiedGlass.b
                direction: PathArc.Clockwise
            }
            PathLine { x: unifiedGlass.drawerX; y: root.barH + unifiedGlass.r }
            PathArc {
                x: unifiedGlass.drawerX - unifiedGlass.r; y: root.barH
                radiusX: unifiedGlass.r; radiusY: unifiedGlass.r
                direction: PathArc.Counterclockwise
            }
            PathLine { x: 0; y: root.barH }
            PathLine { x: 0; y: 0 }
        }
    }

    // Dismiss when clicking below the bar outside the strip body.
    MouseArea {
        visible: root._active
        x: 0
        y: root.barH
        width: parent.width
        height: Math.max(0, parent.height - root.barH)
        onClicked: ThemeSelection.closePicker()
    }

    // Clipped viewport glued to the bottom of the bar so the strip emerges downward smoothly.
    Item {
        id: drawerClip
        visible: root._active
        x: unifiedGlass.drawerX
        y: root.barH
        width: root.bodyWidth
        height: unifiedGlass.animH
        clip: true

        MouseArea { anchors.fill: parent }

        Loader {
            id: contentLoader
            focus: true
            active: root._active
            x: 0
            y: unifiedGlass.animH - root.targetDrawerHeight
            width: root.bodyWidth
            height: root.targetDrawerHeight
            opacity: Math.min(1, root.reveal * 1.35)
            source: Qt.resolvedUrl("WallpaperStripContent.qml")
            onLoaded: {
                contentLoader.item.prepareOpen()
            }
        }

        Connections {
            target: contentLoader.item
            enabled: contentLoader.item !== null
            function onCloseRequested() {
                ThemeSelection.closePicker()
            }
        }
    }
}
