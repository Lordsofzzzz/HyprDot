import QtQuick
import "../"

Canvas {
    required property var samples
    required property string metric
    property real maximum: 100
    readonly property color strokeColor: Colors.accent
    onStrokeColorChanged: requestPaint()
    onSamplesChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.strokeStyle = strokeColor
        ctx.lineWidth = 1.5
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        ctx.beginPath()
        const span = samples.length > 1 ? Math.max(1, samples[samples.length - 1].time - samples[0].time) : 1
        let drawing = false
        for (let i = 0; i < samples.length; ++i) {
            const value = samples[i][metric]
            if (!Number.isFinite(value)) {
                drawing = false
                continue
            }
            const x = width - 1 - (samples[samples.length - 1].time - samples[i].time) * (width - 2) / span
            const y = 1 + (height - 2) * (1 - Math.max(0, value) / maximum)
            if (drawing) ctx.lineTo(x, y)
            else ctx.moveTo(x, y)
            drawing = true
        }
        ctx.stroke()
    }
}
