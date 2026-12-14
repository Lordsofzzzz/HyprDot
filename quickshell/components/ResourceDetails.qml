import QtQuick
import QtQuick.Layouts
import "../"

ColumnLayout {
    id: root
    required property var monitor
    readonly property var reading: monitor.current
    readonly property var raw: monitor.snapshot
    readonly property string metric: monitor.metric
    spacing: 14

    function number(value, unit, digits = 0) {
        return Number.isFinite(value) ? value.toFixed(digits) + unit : ""
    }

    function rows() {
        const d = raw
        const s = reading
        const usage = number(s[metric], "%")
        const card = d.cards?.[metric]
        if (card) {
            const v = d.video
            return [
                [d[metric]?.[2] >= 0 ? "Awake time" : "Utilization", usage],
                ["Temperature", monitor.temp(d[metric]?.[1])],
                ["VRAM", v && v[0] >= 0 && v[1] > 0 ? monitor.size(v[0] / 1024) + " / " + monitor.size(v[1] / 1024) : ""],
                ["Power draw", number(v?.[2], " W", 1)],
                ["GPU clock", number(v?.[3] ?? d.clock?.[0], " MHz")],
                ["Memory clock", number(v?.[4], " MHz")],
                ["Power state", card.state]
            ]
        }
        switch (metric) {
        case "cpu":
            return [
                ["Utilization", usage || "—"],
                ["Temperature", monitor.temp(s.temp)],
                ["Average clock", number(d.clock?.[0], " MHz")],
                ["Threads", number(d.clock?.[1], "")],
                ["Per core", s.cores?.map(v => number(v, "%")).join("    ") || "—"]
            ]
        case "ram":
            return [
                ["Used", monitor.size(s.memory)],
                ["Available", monitor.size((d.ram?.[1] - d.ram?.[0]) / 1048576)],
                ["Total", monitor.size(d.ram?.[1] / 1048576)],
                ["Cached", monitor.size(d.memory?.[0] / 1048576)],
                ["Swap", d.memory?.[2] > 0 ? monitor.size(d.memory[1] / 1048576) + " / " + monitor.size(d.memory[2] / 1048576) : ""]
            ]
        case "disk":
            return [
                ["Filesystem", d.fs],
                ["Used", monitor.size(s.storage)],
                ["Available", monitor.size(d.disk?.[2] / 1048576)],
                ["Total", monitor.size(d.disk?.[1] / 1048576)],
                ["Read", d.io ? monitor.rate(s.read) : ""],
                ["Write", d.io ? monitor.rate(s.write) : ""]
            ]
        case "net":
            return [
                ...(d.address ?? []).map(([name, ip]) => [name, ip]),
                ["Download", monitor.rate(s.down)],
                ["Upload", monitor.rate(s.up)],
                ["Received", monitor.size(d.net?.[0] / 1073741824)],
                ["Sent", monitor.size(d.net?.[1] / 1073741824)]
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
        visible: Number.isFinite(root.reading[metric])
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
