import QtQuick
import "../services"
import "../"

BarIcon {
    visible: Audio.micIndicatorVisible
    symbol: "mic-off"
    color: Colors.urgent
}
