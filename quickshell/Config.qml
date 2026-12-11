pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property int barHeight: 28
    readonly property int barRadius: 6
    readonly property int barOuterMargin: 8
    readonly property int barInnerMargin: 8
    readonly property real barOpacity: 0.9

    readonly property int panelRadius: 16
    readonly property real glassOpacity: 0.6
    readonly property real dimOpacity: 0.5
    readonly property color glassBorder: Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.12)
    readonly property color surface: Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.06)

    readonly property int spacing: 8
    readonly property int tightSpacing: 4
    readonly property int looseSpacing: 8

    readonly property int fontSize: 16
    readonly property int smallFontSize: 14
    readonly property int tinyFontSize: 12

    readonly property int animationDuration: 150
    readonly property int maxNotifications: 5
}
