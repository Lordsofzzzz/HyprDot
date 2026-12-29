import QtQuick
import QtQuick.Layouts
import "../services"

BarIcon {
    sourceSize: symbol === "wifi" ? Qt.size(18, 18) : Qt.size(16, 16)
    Layout.margins: symbol === "wifi" ? 0 : 1

    symbol: Network.barSymbol
}
