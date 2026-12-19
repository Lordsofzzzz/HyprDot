import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "services"
import "components"
import "."

PanelWindow {
    id: panel
    required property NotificationService notifs

    visible: false
    onVisibleChanged: Panels.quickSettingsOpen = visible
    exclusiveZone: -1
    implicitWidth: 540
    implicitHeight: card.implicitHeight
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quick-settings"

    HyprlandFocusGrab {
        windows: [panel]
        active: panel.visible
        onCleared: panel.visible = false
    }

    GlobalShortcut {
        name: "quicksettings"
        description: "Toggle quick settings"
        onPressed: Panels.toggleQuickSettings(null, "")
    }

    Connections {
        target: Panels
        function onToggleQuickSettings(output, page) {
            Panels.toggle(panel, output)
            if (panel.visible && page) card.item.showPage(page, null)
        }
    }

    Loader {
        id: card
        focus: true
        active: panel.visible
        width: parent.width
        sourceComponent: SettingsCard {
            notifications: panel.notifs
            onCloseRequested: panel.visible = false
        }
    }
}
