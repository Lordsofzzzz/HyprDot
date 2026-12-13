import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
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
        if (Panels.quickSettingsOpen) return
        osdIcon     = icon
        osdLabel    = label
        osdProgress = progress
        osdVisible  = true
        hideTimer.restart()
    }

    Connections {
        target: Panels
        function onQuickSettingsOpenChanged() {
            if (Panels.quickSettingsOpen) root.osdVisible = false
        }
    }

    function showVolumeOsd() {
        var sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio) return
        var muted = sink.audio.muted
        var vol   = sink.audio.volume
        var pct   = Math.round(vol * 100)
        var bt    = sink.name ? sink.name.indexOf("bluez") === 0 : false  // Bluetooth headphones
        var icon  = muted    ? "\uE45C"
                  : bt       ? "\uE2A6"
                  : pct < 34 ? "\uE44E"
                  : pct < 67 ? "\uE44C"
                  :            "\uE44A"
        showOsd(icon, muted ? "mute" : pct + "%", muted ? 0 : vol)
    }

    function showMicOsd() {
        var source = Pipewire.defaultAudioSource
        if (!source || !source.audio) return
        var muted = source.audio.muted
        showOsd(muted ? "\uE328" : "\uE326", muted ? "mic off" : "mic on", muted ? 0 : 1)
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    property var sinkAudio:   Pipewire.defaultAudioSink   ? Pipewire.defaultAudioSink.audio   : null
    property var sourceAudio: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null

    Connections {
        target: sinkAudio
        function onVolumeChanged() { if (root._ready) showVolumeOsd() }
        function onMutedChanged()  { if (root._ready) showVolumeOsd() }
    }

    Connections {
        target: sourceAudio
        function onMutedChanged() { if (root._ready) showMicOsd() }
    }

    Connections {
        target: BrightnessService
        function onChanged(pct) {
            var icon = pct < 34 ? "\uE474" : "\uE472"
            showOsd(icon, pct + "%", pct / 100)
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
                radius: Config.squareRadius
                color:  Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)
                border.width: 1
                border.color: Config.glassBorder

                RowLayout {
                    anchors {
                        fill:        parent
                        leftMargin:  14
                        rightMargin: 14
                    }
                    spacing: 12

                    Text {
                        text:             root.osdIcon
                        font.family:      "Phosphor-Fill"
                        font.pixelSize:   18
                        color:            root.osdProgress > 0 ? Colors.accent : Colors.dim
                        verticalAlignment: Text.AlignVCenter
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: Config.squareRadius
                        color: Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.12)

                        Rectangle {
                            width:  parent.width * Math.min(Math.max(root.osdProgress, 0), 1)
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
                        text:              root.osdLabel
                        font.pixelSize:    Config.smallFontSize
                        color:             Colors.dim
                        Layout.minimumWidth: 48
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment:   Text.AlignVCenter
                    }
                }
            }
        }
    }
}
