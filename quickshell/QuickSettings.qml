import QtQuick
import Quickshell
import "services"
import "components"
import "."

OverlayWindow {
    id: panel

    overlayId: "quick-settings"
    layerNamespace: "quick-settings"
    shortcutName: "quicksettings"
    shortcutDescription: "Toggle quick settings"
    fullScreen: false
    implicitWidth: 540
    implicitHeight: card.implicitHeight

    function syncPage() {
        if (panel.visible && card.item && OverlayController.activeId === panel.overlayId && OverlayController.activePage) {
            card.item.showPage(OverlayController.activePage, null)
        }
    }

    Connections {
        target: OverlayController
        function onStateChanged() {
            panel.syncPage()
        }
    }

    Loader {
        id: card
        focus: true
        active: panel.visible
        width: parent.width
        onLoaded: panel.syncPage()
        sourceComponent: SettingsCard {
            onCloseRequested: panel.dismiss()
        }
    }
}
