import QtQuick
import QtQuick.Shapes
import Quickshell
import "../services"
import ".."

Item {
    id: root

    required property var screen
    required property int barH

    readonly property int concaveRadius: 24
    readonly property int bottomRadius: 20
    readonly property int bodyWidth: Math.min(780, Math.max(600, (root.screen?.width ?? 1920) - 2 * concaveRadius - 16))
    readonly property int maxDrawerHeight: Math.max(280, (root.screen?.height ?? 1080) - root.barH - 24)
    readonly property int targetDrawerHeight: Math.min(settingsLoader.implicitHeight || 280, maxDrawerHeight)
    property real animatedHeight: targetDrawerHeight
    Behavior on animatedHeight {
        enabled: root._active && root.reveal >= 0.98
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }
    readonly property bool isDrawerScreen: QuickSettings.screen
        ? QuickSettings.screen === root.screen
        : root.screen === Quickshell.screens[0]
    readonly property bool openRequested: QuickSettings.open && isDrawerScreen
    readonly property bool active: _active
    readonly property bool glassVisible: unifiedGlass.visible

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
        onFinished: if (!root.openRequested) root._active = false
    }

    onOpenRequestedChanged: {
        if (openRequested) {
            closeAnim.stop()
            _active = true
            if (settingsLoader.item) {
                settingsLoader.item.resetCalendar()
                settingsLoader.forceActiveFocus()
                settingsLoader.item.syncPageView(false)
            }
            openAnim.restart()
        } else {
            openAnim.stop()
            if (_active) closeAnim.restart()
        }
    }

    // One continuous T-shaped surface so Hyprland blurs bar + fillets + drawer in a single pass.
    Shape {
        id: unifiedGlass
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        readonly property real w: root.width
        readonly property real animH: Math.round(root.animatedHeight * root.reveal)
        readonly property real r: Math.min(root.concaveRadius, animH * 0.5)
        readonly property real b: Math.min(root.bottomRadius, animH * 0.5)
        readonly property real drawerX: Math.round((w - root.bodyWidth) / 2)
        readonly property real drawerRight: drawerX + root.bodyWidth
        readonly property real totalH: root.barH + animH

        visible: root._active && animH >= 2

        ShapePath {
            fillColor: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.barOpacity)
            strokeWidth: 0
            strokeColor: "transparent"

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

    // Dismiss when clicking below the bar outside the drawer body.
    MouseArea {
        visible: root._active
        x: 0
        y: root.barH
        width: parent.width
        height: Math.max(0, parent.height - root.barH)
        onClicked: QuickSettings.close()
    }

    // Clipped viewport glued to the bottom of the bar so settings emerge downward smoothly.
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
            id: settingsLoader
            focus: true
            active: root._active
            x: 0
            y: unifiedGlass.animH - root.animatedHeight
            width: root.bodyWidth
            height: root.animatedHeight
            opacity: Math.min(1, root.reveal * 1.35)
            onLoaded: {
                settingsLoader.item.resetCalendar()
                settingsLoader.forceActiveFocus()
                settingsLoader.item.syncPageView(false)
            }
            sourceComponent: SettingsCard {
                onCloseRequested: QuickSettings.close()
            }
        }
    }
}
