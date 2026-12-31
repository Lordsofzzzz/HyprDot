import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../"

Slider {
    id: slider
    readonly property bool centered: from < 0
    property real hoverAmp: slider.hovered || slider.pressed || slider.visualFocus ? 2.2 : 0.0
    property real dragBoost: 0.0
    readonly property real waveAmp: hoverAmp + dragBoost
    property real wavePhase: 0.0
    property real _lastPos: 0.0
    readonly property bool waveActive: waveAmp > 0.04

    function pulseWave(dx) {
        wavePhase += dx * 0.34
        dragBoost = Math.min(0.6, Math.max(0.25, Math.abs(dx) * 0.12))
        settleTimer.restart()
    }

    Behavior on hoverAmp {
        NumberAnimation {
            duration: slider.hovered || slider.pressed || slider.visualFocus ? 180 : 260
            easing.type: Easing.OutCubic
        }
    }

    Behavior on dragBoost {
        NumberAnimation {
            duration: slider.pressed && slider.dragBoost > 0 ? 140 : 240
            easing.type: Easing.OutCubic
        }
    }

    Behavior on wavePhase {
        NumberAnimation {
            duration: 130
            easing.type: Easing.OutCubic
        }
    }

    Timer {
        id: settleTimer
        interval: 90
        onTriggered: slider.dragBoost = 0.0
    }

    onPressedChanged: {
        _lastPos = visualPosition
        if (!pressed) {
            settleTimer.stop()
            dragBoost = 0.0
        }
    }

    onVisualPositionChanged: {
        const dx = (visualPosition - _lastPos) * availableWidth
        _lastPos = visualPosition
        if (pressed && Math.abs(dx) > 0.1) {
            pulseWave(dx)
        }
    }

    Layout.fillWidth: true
    implicitHeight: 34
    padding: 4
    to: 100
    wheelEnabled: true
    stepSize: 1

    HoverHandler {
        enabled: slider.enabled
        cursorShape: Qt.PointingHandCursor
    }

    background: Item {
        x: slider.leftPadding
        y: (slider.height - height) / 2
        width: slider.availableWidth
        height: 14

        readonly property real fillStart: slider.centered ? width * Math.min(0.5, slider.visualPosition) : 0
        readonly property real fillEnd: slider.centered ? width * Math.max(0.5, slider.visualPosition) : width * slider.visualPosition

        // Unfilled hairline track (splits cleanly around the wave while dragging)
        Rectangle {
            visible: slider.waveActive && parent.fillStart > 2
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.fillStart - 2)
            height: 2
            color: Config.glassBorder
        }
        Rectangle {
            x: slider.waveActive ? Math.min(parent.width, parent.fillEnd + 2) : 0
            anchors.verticalCenter: parent.verticalCenter
            width: slider.waveActive ? Math.max(0, parent.width - (parent.fillEnd + 2)) : parent.width
            height: 2
            color: Config.glassBorder
        }

        // Resting flat 2px accent fill (0% CPU)
        Rectangle {
            visible: !slider.waveActive
            x: parent.fillStart
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.fillEnd - parent.fillStart)
            height: 2
            color: Colors.accent
        }

        // Interactive flowing sine-wave fill (active only while dragging + settle-out)
        Canvas {
            id: waveCanvas
            anchors.fill: parent
            visible: slider.waveActive
            readonly property real amp: slider.waveAmp
            readonly property real phase: slider.wavePhase
            readonly property real startX: parent.fillStart
            readonly property real endX: parent.fillEnd
            readonly property color strokeColor: Colors.accent

            onVisibleChanged: if (visible) requestPaint()
            onAmpChanged: if (visible) requestPaint()
            onPhaseChanged: if (visible) requestPaint()
            onStartXChanged: if (visible) requestPaint()
            onEndXChanged: if (visible) requestPaint()
            onStrokeColorChanged: if (visible) requestPaint()
            onWidthChanged: if (visible) requestPaint()

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const x0 = startX
                const x1 = endX
                if (x1 - x0 < 1.5) return

                const midY = height / 2
                const k = (Math.PI * 2) / 24.0
                ctx.strokeStyle = strokeColor
                ctx.lineWidth = 2
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.beginPath()

                const step = 1.5
                for (let x = x0; x <= x1; x += step) {
                    const edge = Math.min(1, (x - x0) / 8, (x1 - x) / 10)
                    const y = midY + Math.sin(x * k - phase) * amp * edge
                    if (x === x0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.lineTo(x1, midY)
                ctx.stroke()
            }
        }
    }

    handle: Rectangle {
        visible: slider.centered || slider.hovered || slider.pressed || slider.visualFocus
        width: 8; height: 8; radius: 4
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        y: (slider.height - height) / 2
        color: slider.visualFocus || slider.pressed ? Colors.accent : Colors.fg
        Behavior on color { ColorAnimation { duration: 100 } }
    }
}
