pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property int barHeight: 34
    readonly property int barRadius: 0
    readonly property int barOuterMargin: 0
    readonly property int barInnerMargin: 16
    readonly property real barOpacity: 0.78

    readonly property int panelRadius: 16
    readonly property int softRadius: 2     // small accents: calendar today marker, power menu highlight
    readonly property int squareRadius: 0   // calendar panel + toasts (set 2 for a hint of softness)
    readonly property real glassOpacity: 0.6
    readonly property real denseGlassOpacity: 0.78
    readonly property real dimOpacity: 0.5
    readonly property color glassBorder: typeof Colors === "undefined" ? "transparent" : Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.12)
    readonly property color surface: typeof Colors === "undefined" ? "transparent" : Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.06)

    readonly property int spacing: 8
    readonly property int tightSpacing: 4
    readonly property int looseSpacing: 14

    readonly property int fontSize: 16
    readonly property int smallFontSize: 14
    readonly property int tinyFontSize: 12

    readonly property int animationDuration: 150
    readonly property int maxNotifications: 5
}
