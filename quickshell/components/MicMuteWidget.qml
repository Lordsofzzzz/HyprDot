import QtQuick
import "../services"
import "../"

BarIcon {
    visible: !!AudioStatus.source?.ready && !!AudioStatus.mic?.muted
    symbol: "mic-off"
    color: Colors.urgent
}
