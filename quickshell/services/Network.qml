pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking as QsNetworking
import "network.mjs" as Logic

Singleton {
    id: root

    property bool pageOpen: false
    property string error: ""
    property bool confirmForget: false

    property var _prompt: null
    property var _attempt: null
    property var _managed: null
    property string _ipv4Raw: ""

    signal promptChanged()

    function _deviceType(type) {
        return type === QsNetworking.DeviceType.Wifi ? "wifi" : "other"
    }

    function _securityKind(security) {
        if (security === QsNetworking.WifiSecurityType.Open) return "open"
        if (security === QsNetworking.WifiSecurityType.Owe) return "owe"
        if (security === QsNetworking.WifiSecurityType.WpaPsk) return "wpa"
        if (security === QsNetworking.WifiSecurityType.Wpa2Psk) return "wpa2"
        if (security === QsNetworking.WifiSecurityType.Sae) return "sae"
        return "other"
    }

    function _deviceSnapshot(device) {
        return {
            type: _deviceType(device.type),
            connected: !!device.connected,
        }
    }

    function _networkSnapshot(net) {
        return {
            name: net?.name || "",
            connected: !!net?.connected,
            known: !!net?.known,
            stateChanging: !!net?.stateChanging,
            signalStrength: net?.signalStrength ?? 0,
            securityKind: net ? _securityKind(net.security) : "other",
        }
    }

    function _setPrompt(net) {
        if (_prompt === net) return
        _prompt = net
        promptChanged()
    }

    function _refreshIpv4() {
        _ipv4Raw = ""
        _ipv4Proc.running = false
        if (_managed?.connected && _wifi?.name) {
            _ipv4Proc.running = true
        }
    }

    readonly property var _devices: Logic.toArray(QsNetworking.Networking.devices.values)
    readonly property var _wifi: _devices.find(d => d.type === QsNetworking.DeviceType.Wifi) ?? null
    readonly property var _connectedNetwork: _wifi
        ? (Logic.toArray(_wifi.networks.values).find(n => n.connected) ?? null)
        : null
    readonly property var _summary: Logic.wifiSummary(_wifi, _connectedNetwork, QsNetworking.Networking.wifiEnabled)

    readonly property string barSymbol: Logic.barSymbol(
        _devices.map(d => _deviceSnapshot(d)),
        QsNetworking.Networking.wifiEnabled
    )
    readonly property bool wifiAvailable: _summary.available
    readonly property bool wifiEnabled: _summary.enabled
    readonly property string wifiSymbol: _summary.symbol
    readonly property string wifiDetail: _summary.detail
    readonly property string emptyText: Logic.emptyText(wifiEnabled)

    readonly property var items: pageOpen && wifiEnabled && _wifi ? _wifi.networks.values : []

    readonly property bool prompting: !!_prompt
    readonly property string promptTitle: _prompt?.name || ""
    readonly property bool promptBusy: !!_prompt?.stateChanging

    readonly property var _managedInfo: _managed
        ? Logic.describeManagedNetwork(
            _networkSnapshot(_managed),
            QsNetworking.WifiSecurityType.toString(_managed.security),
            _ipv4Raw
        )
        : ({ title: "", subtitle: "", detailLine: "", canForget: false })

    readonly property bool managing: !!_managed
    readonly property string managedTitle: _managedInfo.title
    readonly property string managedSubtitle: _managedInfo.subtitle
    readonly property string managedDetailLine: _managedInfo.detailLine
    readonly property bool hasSecondaryAction: false
    readonly property string secondaryActionLabel: ""
    readonly property bool canForget: _managedInfo.canForget

    function toggleWifi() {
        QsNetworking.Networking.wifiEnabled = !QsNetworking.Networking.wifiEnabled
    }

    function describeItem(net) {
        return Logic.describeNetwork(_networkSnapshot(net))
    }

    function resetPrompt() {
        error = ""
        _attempt = null
        _setPrompt(null)
    }

    function activate(net) {
        if (!net) return
        const decision = Logic.decideNetworkActivation(_networkSnapshot(net))
        if (decision.action === "none") return
        resetPrompt()
        if (decision.action === "disconnect") {
            net.disconnect()
        } else if (decision.action === "prompt") {
            _setPrompt(net)
        } else if (decision.action === "connect") {
            _attempt = net
            net.connect()
        }
    }

    function submitPassword(secret) {
        if (!_prompt) return
        error = ""
        const target = _prompt
        _attempt = target
        _setPrompt(null)
        target.connectWithPsk(secret)
    }

    function manage(net) {
        if (!net) return
        resetPrompt()
        confirmForget = false
        _managed = net
        _refreshIpv4()
    }

    function closeManaged() {
        confirmForget = false
        _managed = null
        _ipv4Raw = ""
        _ipv4Proc.running = false
    }

    function triggerSecondaryAction() {}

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
        resetPrompt()
        closeManaged()
    }

    onPageOpenChanged: {
        if (!pageOpen) resetPageState()
    }

    Binding {
        target: root._wifi ?? null
        property: "scannerEnabled"
        value: true
        when: root.pageOpen && root.wifiEnabled && !root.prompting && !root.managing && !!root._wifi
    }

    Connections {
        target: root._attempt
        function onConnectedChanged() {
            if (root._attempt?.connected) root._attempt = null
        }
        function onConnectionFailed(reason) {
            const net = root._attempt
            root._attempt = null
            if (!net) return
            const reasonKind = reason === QsNetworking.ConnectionFailReason.WifiNetworkLost ? "lost" : "other"
            const resolved = Logic.resolveConnectionFailure(
                reasonKind,
                Logic.isPersonalSecurity(root._securityKind(net.security))
            )
            root.error = resolved.error
            if (resolved.reprompt) root._setPrompt(net)
        }
    }

    Connections {
        target: root._managed
        function onKnownChanged() {
            if (!root._managed?.known) root.closeManaged()
        }
        function onConnectedChanged() {
            root._refreshIpv4()
        }
    }

    Process {
        id: _ipv4Proc
        command: ["nmcli", "-g", "IP4.ADDRESS", "device", "show", root._wifi?.name || ""]
        stdout: StdioCollector {
            onStreamFinished: root._ipv4Raw = text
        }
    }
}
