import QtQuick
import QtQuick.Controls.impl
import "../"

IconImage {
    required property string symbol
    source: Qt.resolvedUrl("../icons/" + symbol + ".svg")
    sourceSize: Qt.size(16, 16)
    color: pointer.hovered ? Colors.accent : Colors.fg
    HoverHandler { id: pointer }
    Behavior on color { ColorAnimation { duration: 100 } }
}
