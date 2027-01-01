// ── Standalone Wallpaper + Palette picker ──────────────────────────
// Used by picker.qml for first-login / recovery when Bar.qml isn't running.
// During normal desktop sessions, Bar.qml hosts the top-bar-fused WallpaperDrawer.

import QtQuick
import Quickshell
import "components"
import "."

OverlayWindow {
    id: root

    overlayId: "wallpaper"
    layerNamespace: "wallpaper-picker"
    function close() { root.dismiss() }

    signal applied()

    readonly property int bodyWidth: Math.min(760, Math.max(580, root.width - 48))
    readonly property int contentHeight: stripLoader.item ? stripLoader.item.implicitHeight : 146

    onVisibleChanged: {
        if (visible && stripLoader.item) {
            stripLoader.item.prepareOpen()
        } else if (!visible && stripLoader.item) {
            stripLoader.item.endSession()
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()

        Rectangle {
            anchors.centerIn: parent
            width: root.bodyWidth
            height: root.contentHeight
            radius: 20
            color: stripLoader.item
                ? Qt.rgba(stripLoader.item.bg.r, stripLoader.item.bg.g, stripLoader.item.bg.b, Config.denseGlassOpacity)
                : Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)
            Behavior on color { ColorAnimation { duration: 180 } }

            MouseArea { anchors.fill: parent }

            Loader {
                id: stripLoader
                anchors.fill: parent
                focus: true
                source: Qt.resolvedUrl("components/WallpaperStripContent.qml")
                onLoaded: {
                    item.standalone = Qt.binding(() => root.standalone)
                    if (root.visible) item.prepareOpen()
                }
            }

            Connections {
                target: stripLoader.item
                enabled: stripLoader.item !== null
                function onCloseRequested() { root.close() }
                function onApplied() { root.applied() }
            }
        }
    }
}
