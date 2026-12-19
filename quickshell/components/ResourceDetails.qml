import QtQuick
import QtQuick.Layouts
import "../"
import "../services"

ColumnLayout {
    id: root
    required property SystemMonitor monitor
    readonly property var reading: monitor.current
    readonly property string metric: monitor.metric
    spacing: 14

    function number(value, unit, digits = 0) {
        return Number.isFinite(value) ? value.toFixed(digits) + unit : ""
    }

    function rows() {
        const d = monitor.snapshot
        const s = reading
        const usage = number(s[metric], "%")
        const card = d.cards?.[metric]
        if (card) {
            return [
                [card.awakeTime ? "Awake time" : "Utilization", usage],
                ["Temperature", monitor.temp(card.temperature)],
                ["VRAM", d.vramUsed >= 0 && d.vramTotal > 0 ? monitor.size(d.vramUsed) + " / " + monitor.size(d.vramTotal) : ""],
                ["Power draw", number(d.watts, " W", 1)],
                ["GPU clock", number(d.clockMHz, " MHz")],
                ["Memory clock", number(d.memoryClock, " MHz")],
                ["Power state", card.state]
            ]
        }
        switch (metric) {
        case "cpu":
            return [
                ["Utilization", usage || "—"],
                ["Temperature", monitor.temp(s.temp)],
                ["Average clock", number(d.clockMHz, " MHz")],
                ["Threads", number(d.threads, "")],
                ["Per core", s.cores?.map(v => number(v, "%")).join("    ") || "—"]
            ]
        case "ram":
            return [
                ["Used", monitor.size(s.memory)],
                ["Available", monitor.size(d.available)],
                ["Total", monitor.size(d.total)],
                ["Cached", monitor.size(d.cached)],
                ["Swap", d.swapTotal > 0 ? monitor.size(d.swapUsed) + " / " + monitor.size(d.swapTotal) : ""]
            ]
        case "disk":
            return [
                ["Filesystem", d.fs],
                ["Used", monitor.size(s.storage)],
                ["Available", monitor.size(d.available)],
                ["Total", monitor.size(d.total)],
                ["Read", d.io ? monitor.rate(s.read) : ""],
                ["Write", d.io ? monitor.rate(s.write) : ""]
            ]
        case "net":
            return [
                ...(d.address ?? []).map(([name, ip]) => [name, ip]),
                ["Download", monitor.rate(s.down)],
                ["Upload", monitor.rate(s.up)],
                ["Received", monitor.size(d.received)],
                ["Sent", monitor.size(d.sent)]
            ]
        default: return []
        }
    }

    Sparkline {
        Layout.fillWidth: true
        implicitHeight: 56
        samples: root.monitor.samples
        metric: root.metric === "net" ? "down" : root.metric
        maximum: root.metric === "net" ? Math.max(1, ...samples.map(s => s.down || 0)) : 100
        visible: samples.some(s => Number.isFinite(s[metric]))
    }

    Repeater {
        model: root.rows().filter(r => r[1])
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: 16
            Text {
                text: parent.modelData[0]
                textFormat: Text.PlainText
                color: Colors.dim
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
            }
            Text {
                Layout.fillWidth: true
                text: parent.modelData[1]
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignRight
                wrapMode: Text.Wrap
                color: Colors.fg
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
            }
        }
    }
}
