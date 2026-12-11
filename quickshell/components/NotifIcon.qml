// Notification icon shared by the toast and the calendar panel list.
// Real app icon first, then a Phosphor glyph picked by app name.
// Critical notifications always use the warning glyph in the urgent color.

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../"

Item {
    id: root

    property string appIcon: ""
    property string appName: ""
    property int urgency: NotificationUrgency.Normal
    property int iconSize: 16

    readonly property bool critical: urgency === NotificationUrgency.Critical
    readonly property string path: appIcon === ""
        ? ""
        : (appIcon.startsWith("/") ? "file://" + appIcon : Quickshell.iconPath(appIcon, true))
    readonly property bool useImage: !critical && path !== ""

    readonly property string glyph: {
        const name = appName.toLowerCase()
        if (critical)                                         return "\uE4E0"
        if (name.includes("discord"))                         return "\uE61A"
        if (name.includes("firefox") || name.includes("chrome")) return "\uE0F4"
        if (name.includes("telegram"))                        return "\uE398"
        if (name.includes("spotify"))                         return "\uE66E"
        if (name.includes("terminal") || name.includes("kitty")) return "\uE548"
        return "\uE0CE"
    }

    implicitWidth: iconSize
    implicitHeight: iconSize

    Image {
        anchors.fill: parent
        visible: root.useImage
        source: root.useImage ? root.path : ""
        sourceSize: Qt.size(root.iconSize, root.iconSize)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    Text {
        anchors.centerIn: parent
        visible: !root.useImage
        text: root.glyph
        color: root.critical ? Colors.urgent : Colors.accent
        font.family: "Phosphor-Fill"
        font.pixelSize: root.iconSize
    }
}
