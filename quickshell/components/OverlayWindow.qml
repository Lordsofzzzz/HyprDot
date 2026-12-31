import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"

PanelWindow {
    id: root

    required property string overlayId
    required property string layerNamespace
    property string shortcutName: ""
    property string shortcutDescription: ""
    property bool fullScreen: true
    property bool standalone: false
    signal dismissed()

    visible: false
    exclusiveZone: -1
    color: "transparent"

    anchors {
        top: root.fullScreen
        bottom: root.fullScreen
        left: root.fullScreen
        right: root.fullScreen
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: root.layerNamespace

    function dismiss() {
        if (root.standalone) root.visible = false
        else OverlayController.close(root.overlayId)
        root.dismissed()
    }

    HyprlandFocusGrab {
        windows: [root]
        active: root.visible
        onCleared: root.dismiss()
    }

    LazyLoader {
        active: !root.standalone && root.shortcutName !== ""

        GlobalShortcut {
            name: root.shortcutName
            description: root.shortcutDescription
            onPressed: OverlayController.toggle(root.overlayId, null, "")
        }
    }

    Connections {
        target: OverlayController
        enabled: !root.standalone
        function onStateChanged() {
            const open = OverlayController.activeId === root.overlayId
            if (open && OverlayController.activeScreen) root.screen = OverlayController.activeScreen
            root.visible = open
        }
    }
}
