import QtQuick
import Quickshell.Bluetooth

BarIcon {
    readonly property var adapter: Bluetooth.defaultAdapter
    symbol: !adapter?.enabled ? "bluetooth-off"
          : adapter.devices.values.some(device => device.connected) ? "bluetooth-connected"
          : "bluetooth"
}
