import QtQuick
import Quickshell
import Quickshell.Bluetooth

Scope {
    id: root

    required property bool pageOpen
    required property BluetoothDevice managedDevice
    signal unpaired()

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connectedDevice: adapter?.devices.values.find(d => d.connected)
    readonly property bool scanning: scan.running
    property bool showNearby: false
    readonly property var devices: pageOpen && adapter?.enabled
        ? adapter.devices.values.filter(d => d.paired || d.pairing || showNearby) : []

    function toggleScan() {
        showNearby = true
        scan.running = !scan.running
    }

    onPageOpenChanged: {
        scan.stop()
        showNearby = false
    }
    onManagedDeviceChanged: if (managedDevice) scan.stop()
    Component.onDestruction: scan.stop()

    Timer {
        id: scan
        interval: 30000
    }

    // Restore the adapter's previous discovery state when our scan ends.
    Binding {
        target: root.adapter ?? null
        property: "discovering"
        value: true
        when: root.scanning && root.pageOpen && !!root.adapter?.enabled
    }

    Connections {
        target: root.managedDevice
        function onPairedChanged() {
            if (!root.managedDevice?.paired) root.unpaired()
        }
    }

    function available(device) {
        return device.pairing || (!device.blocked
            && device.state !== BluetoothDeviceState.Connecting
            && device.state !== BluetoothDeviceState.Disconnecting)
    }

    function selectDevice(device) {
        if (device.pairing) device.cancelPair()
        else if (!device.paired) device.pair()
        else device.connected = !device.connected
    }

    function toggleTrust() {
        managedDevice.trusted = !managedDevice.trusted
    }
}
