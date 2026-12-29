pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth as QsBluetooth
import "bluetooth.mjs" as Logic

Singleton {
    id: root

    property bool pageOpen: false
    property bool confirmForget: false

    readonly property string _config: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    property bool _showNearby: false
    property var _managed: null
    property var _pairing: Logic.createPairingState()
    property var _pairingDevice: null

    readonly property string error: _pairing?.error ?? ""
    readonly property bool _agentNeeded: enabled && (_pairing?.phase ?? "idle") !== "idle"

    function _stateKind(state) {
        if (state === QsBluetooth.BluetoothDeviceState.Connecting) return "connecting"
        if (state === QsBluetooth.BluetoothDeviceState.Disconnecting) return "disconnecting"
        return "other"
    }

    function _deviceSnapshot(device) {
        return {
            name: device?.name || "",
            address: device?.address || "",
            connected: !!device?.connected,
            paired: !!device?.paired,
            pairing: !!device?.pairing,
            blocked: !!device?.blocked,
            trusted: !!device?.trusted,
            stateKind: device ? _stateKind(device.state) : "other",
            batteryAvailable: !!device?.batteryAvailable,
            battery: device?.battery ?? 0,
        }
    }

    function _applyPairingResult(res, cancelTarget) {
        const prev = _pairingDevice
        const effects = res.effects
        _pairing = res.state
        if (effects.stopScan) _scan.stop()
        if (effects.closeManaged) closeManaged()
        if (effects.stopTimers) {
            _watchdog.stop()
            _settle.stop()
        }
        if (effects.cancelPair) {
            const target = cancelTarget || prev
            if (target?.pairing) target.cancelPair()
        }
        if (res.state.phase === "idle") {
            _pairingDevice = null
        }
        if (effects.startPair && _pairingDevice) {
            _pairingDevice.pair()
        }
        if (effects.startWatchdogMs > 0) {
            _watchdog.interval = effects.startWatchdogMs
            _watchdog.restart()
        }
        if (effects.startSettleMs > 0) {
            _settle.interval = effects.startSettleMs
            _settle.restart()
        }
    }

    readonly property var _adapter: QsBluetooth.Bluetooth.defaultAdapter
    readonly property var _connectedDevice: _adapter
        ? (Logic.toArray(_adapter.devices.values).find(d => d.connected) ?? null)
        : null
    readonly property var _summary: Logic.bluetoothSummary(
        !!_adapter?.enabled,
        !!_adapter,
        _connectedDevice ? _deviceSnapshot(_connectedDevice) : null
    )

    readonly property bool available: _summary.available
    readonly property bool enabled: _summary.enabled
    readonly property string symbol: _summary.symbol
    readonly property string detail: _summary.detail

    readonly property bool scanning: _scan.running
    readonly property bool canScan: enabled && !managing
    readonly property string scanLabel: scanning ? "Stop scan" : "Scan"
    readonly property string emptyText: Logic.emptyText(enabled, scanning, _showNearby)

    readonly property var items: pageOpen && enabled && _adapter
        ? Logic.toArray(_adapter.devices.values).filter(d => Logic.isDeviceVisible(d, root._showNearby))
        : []

    readonly property var _managedInfo: _managed
        ? Logic.describeManagedBluetooth(_deviceSnapshot(_managed))
        : ({ title: "", subtitle: "", detailLine: "", secondaryActionLabel: "", canForget: false })

    readonly property bool managing: !!_managed
    readonly property string managedTitle: _managedInfo.title
    readonly property string managedSubtitle: _managedInfo.subtitle
    readonly property string managedDetailLine: _managedInfo.detailLine
    readonly property bool hasSecondaryAction: true
    readonly property string secondaryActionLabel: _managedInfo.secondaryActionLabel
    readonly property bool canForget: true

    function toggleEnabled() {
        if (_adapter) _adapter.enabled = !_adapter.enabled
    }

    function toggleScan() {
        _showNearby = true
        _scan.running = !_scan.running
    }

    function describeItem(device) {
        return Logic.describeBluetoothDevice(_deviceSnapshot(device), _pairing?.deviceId ?? "")
    }

    function activate(device) {
        if (!device) return
        const decision = Logic.decideBluetoothActivation(_deviceSnapshot(device), _pairing?.deviceId ?? "")
        if (decision.action === "cancelPair") {
            _applyPairingResult(Logic.cancelPairing(_pairing), device)
        } else if (decision.action === "pair") {
            const previous = _pairingDevice
            _pairingDevice = device
            _applyPairingResult(Logic.beginPairing(_pairing, _deviceSnapshot(device), enabled), previous)
        } else if (decision.action === "toggleConnect") {
            device.connected = decision.nextConnected
        }
    }

    function manage(device) {
        if (!device) return
        _scan.stop()
        confirmForget = false
        _pairing = Logic.clearPairingError(_pairing)
        _managed = device
    }

    function closeManaged() {
        confirmForget = false
        _managed = null
    }

    function triggerSecondaryAction() {
        confirmForget = false
        if (_managed) _managed.trusted = !_managed.trusted
    }

    function requestForget() {
        if (!_managed) return
        const next = Logic.nextForgetState(confirmForget)
        confirmForget = next.confirmForget
        if (next.shouldForget) {
            const target = _managed
            closeManaged()
            target.forget()
        }
    }

    function resetPageState() {
        _scan.stop()
        _showNearby = false
        closeManaged()
    }

    onEnabledChanged: {
        if (!enabled) _applyPairingResult(Logic.handleAdapterDisabled(_pairing))
    }

    onPageOpenChanged: {
        _pairing = Logic.handlePageOpenChanged(_pairing, pageOpen)
        if (!pageOpen) resetPageState()
    }

    Component.onDestruction: {
        _scan.stop()
        _watchdog.stop()
        _settle.stop()
    }

    // On-demand BlueZ Agent1 wrapper. Runs only while Bluetooth is enabled and
    // pairing is active; stdinEnabled lets EOF tear down bluetoothctl on exit.
    Process {
        id: _pairingAgent
        command: ["bash", root._config + "/scripts/bluetooth-agent"]
        stdinEnabled: true
        running: root._agentNeeded
        stdout: SplitParser {
            onRead: line => root._applyPairingResult(Logic.handleAgentLine(root._pairing, line, root.pageOpen))
        }
        stderr: SplitParser {
            onRead: line => {
                if (line.trim()) console.warn("[bluetooth-agent]", line)
            }
        }
        onExited: (code, status) => {
            root._applyPairingResult(Logic.handleAgentExited(root._pairing, code, root.pageOpen))
        }
    }

    Timer {
        id: _scan
        interval: 30000
    }

    Timer {
        id: _watchdog
        onTriggered: root._applyPairingResult(
            Logic.handleWatchdogTick(root._pairing, root._pairingDevice ? root._deviceSnapshot(root._pairingDevice) : null, root.pageOpen)
        )
    }

    Timer {
        id: _settle
        onTriggered: root._applyPairingResult(
            Logic.handleSettleTick(root._pairing, root._pairingDevice ? root._deviceSnapshot(root._pairingDevice) : null, root.pageOpen)
        )
    }

    // Restore the adapter's previous discovery state when our scan ends.
    Binding {
        target: root._adapter ?? null
        property: "discovering"
        value: true
        when: root.scanning && root.pageOpen && root.enabled
    }

    Connections {
        target: root._managed
        function onPairedChanged() {
            if (!root._managed?.paired) root.closeManaged()
        }
    }

    Connections {
        target: root._pairingDevice
        function onPairingChanged() {
            if (root._pairingDevice) {
                root._applyPairingResult(
                    Logic.handlePairingDeviceUpdate(root._pairing, root._deviceSnapshot(root._pairingDevice), root.pageOpen)
                )
            }
        }
        function onPairedChanged() {
            if (root._pairingDevice) {
                root._applyPairingResult(
                    Logic.handlePairingDeviceUpdate(root._pairing, root._deviceSnapshot(root._pairingDevice), root.pageOpen)
                )
            }
        }
    }
}
