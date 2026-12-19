import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    required property bool active
    required property string metric
    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string script: config + "/scripts/system-stats"

    // Discover cards before opening System so the panel can size itself immediately.
    Process {
        command: ["bash", root.script, "cards"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: if (!root.previous) root.updateCards(root.parseSnapshot(text))
        }
    }

    onActiveChanged: if (!active) {
        reader.running = false
        previous = null
        samples = []
    }
    onMetricChanged: if (active) poll.restart()

    property var cards: ({})
    readonly property var snapshot: previous?.detail === metric ? previous : ({})
    property var previous: null
    property var gpuIds: []
    property var samples: []
    readonly property var current: samples[samples.length - 1] ?? {}
    readonly property int minutes: Math.floor((current.time ?? 0) / 60)
    readonly property string uptime: current.time ? "Up " + Math.floor(minutes / 60) + "h " + minutes % 60 + "m" : ""

    function rateOfChange(value, last, seconds) {
        const change = value - last
        return change >= 0 && seconds > 0 ? change / seconds : NaN
    }

    function percent(used, total) {
        return total > 0 ? Math.max(0, Math.min(100, 100 * used / total)) : NaN
    }

    function parseSnapshot(text) {
        const data = { cards: {} }
        for (const line of text.trim().split("\n")) {
            const [key, ...fields] = line.split(/\s+/)
            if (key === "card") {
                const [id, vendor, state] = fields
                data.cards[id] = { vendor, state }
                continue
            }
            if (key === "address") {
                data.address = [...(data.address ?? []), fields]
                continue
            }
            data[key] = ["detail", "model", "fs"].includes(key)
                ? fields.join(" ") : fields.map(Number)
        }
        // Name detail fields and convert sizes to GiB.
        if (data.detail === "ram") {
            data.available = (data.ram?.[1] - data.ram?.[0]) / 1048576
            data.total = data.ram?.[1] / 1048576
            data.cached = data.memory?.[0] / 1048576
            data.swapUsed = data.memory?.[1] / 1048576
            data.swapTotal = data.memory?.[2] / 1048576
        } else if (data.detail === "disk") {
            data.available = data.disk?.[2] / 1048576
            data.total = data.disk?.[1] / 1048576
        } else if (data.detail === "net") {
            data.received = data.net?.[0] / 1073741824
            data.sent = data.net?.[1] / 1073741824
        }
        data.clockMHz = data.clock?.[0]
        data.threads = data.clock?.[1]
        if (data.video) {
            const [used, total, watts, gpuClock, memoryClock] = data.video
            data.vramUsed = used / 1024
            data.vramTotal = total / 1024
            data.watts = watts
            data.clockMHz = gpuClock ?? data.clockMHz
            data.memoryClock = memoryClock
        }
        return data
    }

    function updateCards(data) {
        const ids = Object.keys(data.cards)
        // Keep delegates and keyboard focus intact across samples.
        if (ids.join() !== gpuIds.join()) gpuIds = ids
        for (const id of ids) {
            const card = data.cards[id]
            card.awakeTime = data[id]?.[2] >= 0
            card.temperature = data[id]?.[1]
            const peers = ids.filter(key => data.cards[key].vendor === card.vendor)
            card.label = peers.length > 1 ? card.vendor + " " + (peers.indexOf(id) + 1) : card.vendor
        }
        cards = data.cards
    }

    function sample(text) {
        const data = parseSnapshot(text)
        // Keep the last complete baseline if a read was interrupted.
        if (!Number.isFinite(data.time?.[0]) || !Number.isFinite(data.cpu?.[0])
                || !Number.isFinite(data.cpu?.[1])) return

        updateCards(data)
        const s = {
            time: data.time[0],
            temp: data.temp?.[0] / 1000,
            ram: percent(...(data.ram ?? [])),
            memory: data.ram?.[0] / 1048576,
            disk: percent(...(data.disk ?? [])),
            storage: data.disk?.[0] / 1048576
        }
        const dt = previous ? s.time - previous.time[0] : 0
        for (const id of gpuIds) {
            s[id] = data[id]?.[0]
            // Intel RC6 measures deep sleep. Its complement is awake time.
            const idle = data[id]?.[2] - previous?.[id]?.[2]
            if (idle >= 0 && dt > 0) {
                const elapsed = dt * 1000
                s[id] = percent(elapsed - idle, elapsed)
            }
        }
        if (dt > 0) {
            const busy = data.cpu[0] - previous.cpu[0]
            s.cpu = percent(busy, busy + data.cpu[1] - previous.cpu[1])
            s.down = rateOfChange(data.net?.[0], previous.net?.[0], dt)
            s.up = rateOfChange(data.net?.[1], previous.net?.[1], dt)
            if (data.io && previous.io) {
                s.read = 512 * rateOfChange(data.io[0], previous.io[0], dt)
                s.write = 512 * rateOfChange(data.io[1], previous.io[1], dt)
            }
            if (data.cores && previous.cores) {
                s.cores = []
                for (let i = 0; i < data.cores.length; i += 2) {
                    const active = data.cores[i] - previous.cores[i]
                    s.cores.push(percent(active, active + data.cores[i + 1] - previous.cores[i + 1]))
                }
            }
        }
        previous = data
        samples = samples.filter(p => s.time - p.time <= 30).concat(s)
    }

    Process {
        id: reader
        command: ["bash", root.script, root.metric]
        stdout: StdioCollector { onStreamFinished: if (root.active) root.sample(text) }
    }
    Timer {
        id: poll
        running: root.active
        triggeredOnStart: true
        interval: 1000
        repeat: true
        onTriggered: if (!reader.running) reader.running = true
    }

    function temp(value) {
        return Number.isFinite(value) ? Math.round(value) + "°C" : ""
    }

    function size(value) {
        if (!Number.isFinite(value)) return ""
        return value < 1 ? Math.round(value * 1024) + " MiB" : value.toFixed(1) + " GiB"
    }

    function rate(value) {
        if (!Number.isFinite(value) || value < 0) return "—"
        if (value < 1024) return Math.round(value) + " B/s"
        return value < 1048576 ? Math.round(value / 1024) + " KiB/s" : (value / 1048576).toFixed(1) + " MiB/s"
    }

}
