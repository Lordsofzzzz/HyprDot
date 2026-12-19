import QtQuick
import Quickshell
import Quickshell.Networking

Scope {
    id: root

    property WifiNetwork prompt: null
    property WifiNetwork attempt: null
    property string error: ""

    function personal(network) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security)
    }

    function reset() {
        error = ""
        attempt = null
        prompt = null
    }

    function selectNetwork(network) {
        reset()
        if (network.connected) {
            network.disconnect()
        } else if (!network.known && personal(network)) {
            prompt = network
        } else {
            attempt = network
            network.connect()
        }
    }

    function submitPassword(secret) {
        error = ""
        attempt = prompt
        prompt = null
        attempt.connectWithPsk(secret)
    }

    Connections {
        target: root.attempt
        function onConnectedChanged() {
            if (root.attempt?.connected) root.attempt = null
        }
        function onConnectionFailed(reason) {
            const network = root.attempt
            root.attempt = null
            if (reason === ConnectionFailReason.WifiNetworkLost) {
                root.error = "Network out of range"
            } else if (root.personal(network)) {
                root.error = "Connection failed. Check the password and try again."
                root.prompt = network
            } else {
                root.error = "Could not connect. Check the network settings."
            }
        }
    }
}
