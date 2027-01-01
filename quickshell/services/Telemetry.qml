pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower as QsUPower
import "telemetry.mjs" as Logic

Singleton {
    id: root

    property bool systemActive: false
    property string systemMetric: ""
    property bool batteryDetailsOpen: false

    readonly property string _config: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string _script: _config + "/scripts/system-stats"

    property var _previous: null
    property var _cards: ({})
    property var gpuIds: []
    property var samples: []
    readonly property var current: samples.length > 0 ? samples[samples.length - 1] : ({})
    readonly property string uptime: Logic.formatUptime(current.time)

    function _applyCards(nextIds, nextCards) {
        if (nextIds.join() !== gpuIds.join()) gpuIds = nextIds
        _cards = nextCards
    }

    function _ingest(text) {
        const result = Logic.ingestSnapshot(text, _previous, samples, 30)
        if (!result.valid) return
        _applyCards(result.gpuIds, result.cards)
        _previous = result.snapshot
        samples = result.samples
    }

    function describeGpuOverview(id) {
        return Logic.describeGpuOverview(_cards[id], current[id], !!current.time)
    }

    function describeHeading(metric, fallbackTitle) {
        return Logic.describeResourceHeading(metric, _previous, _cards, fallbackTitle)
    }

    function describeResource(metric) {
        return Logic.describeResourceDetail(metric, _previous, current, _cards, samples)
    }

    function formatTemp(value) { return Logic.formatTemp(value) }
    function formatBytes(value) { return Logic.formatBytes(value) }
    function formatRate(value) { return Logic.formatRate(value) }

    // Discover cards before opening System so the panel can size itself immediately.
    Process {
        id: _inventory
        command: ["bash", root._script, "cards"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (root._previous) return
                const parsed = Logic.parseSnapshot(text)
                if (!parsed) return
                const built = Logic.buildCardsMap(parsed.cards)
                root._applyCards(built.gpuIds, built.cards)
            }
        }
    }

    Process {
        id: _reader
        command: ["bash", root._script, root.systemMetric]
        stdout: StdioCollector {
            onStreamFinished: if (root.systemActive) root._ingest(text)
        }
    }

    Timer {
        id: _poll
        running: root.systemActive
        triggeredOnStart: true
        interval: 1000
        repeat: true
        onTriggered: if (!_reader.running) _reader.running = true
    }

    onSystemActiveChanged: {
        if (!systemActive) {
            _reader.running = false
            _previous = null
            samples = []
        }
    }

    onSystemMetricChanged: {
        if (systemActive) _poll.restart()
    }

    // Battery telemetry (UPower + sysfs attributes + 30s wattage history)
    function _batteryStateKind(state) {
        if (state === QsUPower.UPowerDeviceState.Charging) return "charging"
        if (state === QsUPower.UPowerDeviceState.Discharging) return "discharging"
        if (state === QsUPower.UPowerDeviceState.FullyCharged) return "full"
        if (state === QsUPower.UPowerDeviceState.PendingCharge) return "pendingCharge"
        return "other"
    }

    readonly property var _batteryDev: QsUPower.UPower.displayDevice
    readonly property var _batteryPacks: Logic.toArray(QsUPower.UPower.devices.values).filter(
        d => d.ready && d.isLaptopBattery && d.isPresent
    )
    readonly property var _batteryPack: _batteryPacks.length === 1 ? _batteryPacks[0] : null
    readonly property string _batterySysfsBase: _batteryPack && _batteryPack.nativePath
        ? "/sys/class/power_supply/" + _batteryPack.nativePath + "/"
        : ""

    readonly property var _batterySummary: Logic.describeBatterySummary({
        present: !!_batteryDev?.ready && _batteryDev.isPresent,
        percentage: _batteryDev?.percentage ?? 0,
        stateKind: _batteryStateKind(_batteryDev?.state ?? 0),
        stateLabel: QsUPower.UPowerDeviceState.toString(_batteryDev?.state ?? 0),
        changeRate: _batteryDev?.changeRate ?? 0,
    })

    readonly property bool batteryPresent: _batterySummary?.present ?? false
    readonly property int batteryPercent: _batterySummary?.percent ?? 0
    readonly property bool batteryCharging: _batterySummary?.charging ?? false
    readonly property bool batteryDischarging: _batterySummary?.discharging ?? false
    readonly property bool batteryFull: _batterySummary?.full ?? false
    readonly property bool batteryCritical: _batterySummary?.critical ?? false
    readonly property bool batteryAccented: _batterySummary?.accented ?? false
    readonly property string batterySymbol: _batterySummary?.symbol ?? "battery-critical"
    readonly property string batteryBarLabel: _batterySummary?.barLabel ?? "0%"
    readonly property string batteryOverviewDetail: _batterySummary?.overviewDetail ?? ""
    readonly property string batteryPowerText: _batterySummary?.powerText ?? ""

    property var _batteryAlertState: Logic.initialBatteryAlertState()

    function _checkBatteryAlert() {
        const res = Logic.evaluateBatteryAlert(_batteryAlertState, _batterySummary)
        _batteryAlertState = res.state
        if (res.alert) {
            _batteryAlertProc.exec([
                "notify-send",
                "-a", "Battery",
                "-u", res.alert.urgency,
                "-h", "string:x-canonical-private-synchronous:hyprdot-battery",
                res.alert.summary,
                res.alert.body,
            ])
        }
    }

    onBatteryPresentChanged: _checkBatteryAlert()
    onBatteryPercentChanged: _checkBatteryAlert()
    onBatteryDischargingChanged: _checkBatteryAlert()
    Component.onCompleted: _checkBatteryAlert()

    Process {
        id: _batteryAlertProc
    }

    FileView {
        id: _thresholdFile
        path: root.batteryDetailsOpen && root._batterySysfsBase
            ? root._batterySysfsBase + "charge_control_end_threshold"
            : ""
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: _cycleFile
        path: root.batteryDetailsOpen && root._batterySysfsBase
            ? root._batterySysfsBase + "cycle_count"
            : ""
        blockLoading: true
        printErrors: false
    }

    readonly property var batteryDetails: Logic.describeBatteryDetails(_batterySummary, {
        timeToFull: _batteryDev?.timeToFull ?? 0,
        timeToEmpty: _batteryDev?.timeToEmpty ?? 0,
        limit: Number(_thresholdFile.text()) || 0,
        cycles: Number(_cycleFile.text()) || 0,
        healthSupported: !!_batteryPack?.healthSupported,
        healthPercentage: _batteryPack?.healthPercentage ?? 0,
    })

    property var batterySamples: []
    property real batteryPowerMaximum: 1

    onBatteryDetailsOpenChanged: {
        if (!batteryDetailsOpen) {
            batterySamples = []
            batteryPowerMaximum = 1
        }
    }

    Timer {
        running: root.batteryDetailsOpen && root.batteryPowerText !== ""
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const next = Logic.appendBatteryPowerSample(
                root.batterySamples,
                Date.now() / 1000,
                root.batteryCharging,
                root._batterySummary.watts,
                30
            )
            root.batterySamples = next.samples
            root.batteryPowerMaximum = next.maximum
        }
    }
}
