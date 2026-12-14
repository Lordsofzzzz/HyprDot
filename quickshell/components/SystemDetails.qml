import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../services"
import "../"

StackLayout {
    id: root
    currentIndex: selection ? 1 : 0
    signal opened()
    property Item selection: null
    readonly property string metric: selection?.metric ?? ""
    readonly property string heading: selection ? snapshot.model || selection.text : "System"
    readonly property var snapshot: previous?.detail === metric ? previous : ({})

    function leave() {
        const button = selection
        selection = null
        button.forceActiveFocus(Qt.OtherFocusReason)
    }

    property var previous: null
    property var gpuIds: []
    property var samples: []
    readonly property var current: samples[samples.length - 1] ?? {}
    readonly property int minutes: Math.floor((current.time ?? 0) / 60)
    readonly property string uptime: current.time ? "Up " + Math.floor(minutes / 60) + "h " + minutes % 60 + "m" : ""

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
        return data
    }

    function sample(text) {
        const data = parseSnapshot(text)
        const ids = Object.keys(data.cards)
        // Keep delegates and keyboard focus intact across samples.
        if (ids.join() !== gpuIds.join()) gpuIds = ids
        for (const id of ids) {
            const card = data.cards[id]
            const peers = ids.filter(key => data.cards[key].vendor === card.vendor)
            card.label = peers.length > 1 ? card.vendor + " " + (peers.indexOf(id) + 1) : card.vendor
        }
        if (!data.time || !data.cpu) {
            previous = data
            overview.ensurePolished()
            root.ensurePolished()
            return
        }
        const s = {
            time: data.time[0],
            temp: data.temp?.[0] / 1000,
            ram: percent(...(data.ram ?? [])),
            memory: data.ram?.[0] / 1048576,
            disk: percent(...(data.disk ?? [])),
            storage: data.disk?.[0] / 1048576
        }
        for (const id of ids) {
            s[id] = data[id]?.[0]
            // Intel RC6 measures deep sleep. Its complement is awake time.
            const idle = data[id]?.[2] - previous?.[id]?.[2]
            if (idle >= 0 && s.time > previous.time[0]) {
                const elapsed = (s.time - previous.time[0]) * 1000
                s[id] = percent(elapsed - idle, elapsed)
            }
        }
        if (previous?.time && s.time > previous.time[0]) {
            const dt = s.time - previous.time[0]
            const busy = data.cpu[0] - previous.cpu[0]
            s.cpu = percent(busy, busy + data.cpu[1] - previous.cpu[1])
            s.down = (data.net?.[0] - previous.net?.[0]) / dt
            s.up = (data.net?.[1] - previous.net?.[1]) / dt
            if (data.io && previous.io) {
                s.read = 512 * (data.io[0] - previous.io[0]) / dt
                s.write = 512 * (data.io[1] - previous.io[1]) / dt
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
        readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
        command: ["bash", config + "/scripts/system-stats", root.metric]
        stdout: StdioCollector { onStreamFinished: root.sample(text) }
    }
    Timer {
        id: poll
        running: true
        triggeredOnStart: true
        interval: 1000
        repeat: true
        onTriggered: if (!reader.running) reader.running = true
    }

    component Label: Text {
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: Colors.fg
    }

    function temp(value) {
        return Number.isFinite(value) ? Math.round(value) + "°C" : ""
    }

    function size(value) {
        if (!Number.isFinite(value)) return ""
        return value < 1 ? Math.round(value * 1024) + " MiB" : value.toFixed(1) + " GiB"
    }

    function rate(value) {
        if (!(value >= 0)) return "—"
        if (value < 1024) return Math.round(value) + " B/s"
        return value < 1048576 ? Math.round(value / 1024) + " KiB/s" : (value / 1048576).toFixed(1) + " MiB/s"
    }

    component Resource: Controls.AbstractButton {
        id: button
        readonly property bool highlighted: hovered || visualFocus
        required property string metric
        Layout.fillWidth: true
        implicitHeight: 32
        padding: 0
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        background: null
        onClicked: {
            root.selection = button
            root.opened()
            poll.restart()
        }
    }

    component Stat: Resource {
        id: row
        required property string detail
        property real value: root.current[metric] ?? NaN
        property bool gauge: false
        contentItem: RowLayout {
            spacing: 14
            Label {
                Layout.preferredWidth: 66
                text: row.text
                color: row.highlighted ? Colors.accent : Colors.fg
            }
            Item {
                Layout.fillWidth: true
                implicitHeight: 24
                Sparkline {
                    anchors.fill: parent
                    visible: !row.gauge
                    samples: root.samples
                    metric: row.metric
                }
                Rectangle {
                    visible: row.gauge && Number.isFinite(row.value)
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 2
                    color: Config.glassBorder
                    Rectangle {
                        height: parent.height
                        width: parent.width * (row.value || 0) / 100
                        color: Colors.accent
                    }
                }
            }
            Label {
                Layout.preferredWidth: 46
                horizontalAlignment: Text.AlignRight
                text: Number.isFinite(row.value) ? Math.round(row.value) + "%" : "—"
            }
            Label {
                Layout.preferredWidth: 84
                horizontalAlignment: Text.AlignRight
                color: Colors.dim
                font.pixelSize: Config.tinyFontSize
                text: row.detail
            }
        }
    }

    ColumnLayout {
        id: overview
        spacing: 8
        Stat { text: "CPU"; metric: "cpu"; detail: root.temp(root.current.temp) }
        Repeater {
            model: root.gpuIds
            Stat {
                required property string modelData
                readonly property var card: root.previous?.cards[modelData]
                metric: modelData
                text: card?.label ?? "GPU"
                detail: ["suspended", "suspending"].includes(card?.state) ? "Inactive"
                    : !root.previous?.time ? ""
                    : root.previous?.[metric]?.[2] >= 0 ? "Awake time"
                    : root.temp(root.previous?.[metric]?.[1]) || (Number.isFinite(value) ? "" : "Unavailable")
            }
        }
        Stat { text: "Memory"; metric: "ram"; detail: root.size(root.current.memory) }
        Stat { text: "Storage"; metric: "disk"; gauge: true; detail: root.size(root.current.storage) }
        Stat {
            visible: BatteryStatus.present
            text: "Battery"
            metric: "battery"
            gauge: true
            value: BatteryStatus.pct
            detail: BatteryStatus.powerText ? (BatteryStatus.charging ? "+" : "−") + BatteryStatus.powerText
                : BatteryStatus.state === UPowerDeviceState.PendingCharge ? "On hold"
                : BatteryStatus.full ? "Full" : UPowerDeviceState.toString(BatteryStatus.state)
        }
        Resource {
            id: network
            Layout.topMargin: 12
            text: "Network"
            metric: "net"
            contentItem: RowLayout {
                Label {
                    Layout.fillWidth: true
                    color: network.highlighted ? Colors.accent : Colors.dim
                    text: "↑  " + root.rate(root.current.up)
                }
                Label {
                    color: network.highlighted ? Colors.accent : Colors.dim
                    text: "↓  " + root.rate(root.current.down)
                }
            }
        }
    }

    Component { id: batteryPage; BatteryDetails {} }
    Component { id: resourcePage; ResourceDetails { monitor: root } }

    Loader {
        Layout.fillWidth: true
        active: !!root.selection
        sourceComponent: root.metric === "battery" ? batteryPage : resourcePage
    }
}
