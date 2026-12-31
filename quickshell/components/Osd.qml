import QtQuick
import QtQuick.Layouts
import Quickshell
import QtQuick.Controls.impl
import Quickshell.Wayland
import "../"
import "../services"

Scope {
    id: root

    property bool _ready: false
    Component.onCompleted: Qt.callLater(function() { root._ready = true })

    property string osdIcon:     ""
    property string osdLabel:    ""
    property real   osdProgress: 0
    property bool   osdVisible:  false

    function showOsd(icon, label, progress) {
        if (OverlayController.suppressOsd) return
        osdIcon     = icon
        osdLabel    = label
        osdProgress = progress
        osdVisible  = true
        hideTimer.restart()
    }

    Connections {
        target: OverlayController
        function onSuppressOsdChanged() {
            if (OverlayController.suppressOsd) root.osdVisible = false
        }
    }

    Connections {
        target: Audio
        function onOutputFeedback(icon, label, progress) {
            if (root._ready) showOsd(icon, label, progress)
        }
        function onMicFeedback(icon, label, progress) {
            if (root._ready) showOsd(icon, label, progress)
        }
    }

    Connections {
        target: BrightnessService
        function onFeedback(icon, label, progress) {
            showOsd(icon, label, progress)
        }
    }

    Timer {
        id: hideTimer
        interval: 1800
        onTriggered: root.osdVisible = false
    }

    LazyLoader {
        active: root.osdVisible

        PanelWindow {
            anchors.bottom: true
            margins.bottom: 56
            exclusiveZone: 0
            implicitWidth:  260
            implicitHeight: 44
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "quickshell-osd"

            Rectangle {
                anchors.fill: parent
                radius: 14
                color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 16
                        rightMargin: 16
                    }
                    spacing: 12

                    IconImage {
                        source: "../icons/" + root.osdIcon + ".svg"
                        sourceSize: Qt.size(18, 18)
                        color: root.osdProgress > 0 ? Colors.accent : Colors.dim
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 2
                        radius: 1
                        color: Config.glassBorder

                        Rectangle {
                            width: parent.width * Math.min(Math.max(root.osdProgress, 0), 1)
                            height: parent.height
                            radius: parent.radius
                            color: Colors.accent

                            Behavior on width {
                                NumberAnimation {
                                    duration: 80
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }

                    Text {
                        text: root.osdLabel
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                        color: Colors.dim
                        Layout.minimumWidth: 48
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }
}
