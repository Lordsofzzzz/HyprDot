import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

BarIcon {
    sourceSize: symbol === "wifi" ? Qt.size(18, 18) : Qt.size(16, 16)
    Layout.margins: symbol === "wifi" ? 0 : 1

    readonly property var devices: Networking.devices.values
    readonly property var activeDevice: devices.find(device => device.connected)

    symbol: activeDevice ? (activeDevice.type === DeviceType.Wifi ? "wifi" : "ethernet")
          : Networking.wifiEnabled && devices.some(device => device.type === DeviceType.Wifi)
            ? "wifi-disconnected" : "wifi-off"
}
