import QtQuick
import QtQuick.Controls.impl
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

    implicitWidth: iconSize
    implicitHeight: iconSize

    Image {
        id: app
        anchors.fill: parent
        sourceSize: Qt.size(root.iconSize, root.iconSize)
        fillMode: Image.PreserveAspectFit
        source: {
            if (root.critical) return ""
            if (!root.appIcon) return root.appName ? Quickshell.iconPath(root.appName.toLowerCase(), true) : ""
            if (root.appIcon.startsWith("/")) return "file://" + root.appIcon
            if (root.appIcon.startsWith("file:")) return root.appIcon
            return Quickshell.iconPath(root.appIcon, true)
        }
    }

    IconImage {
        anchors.centerIn: parent
        visible: app.status !== Image.Ready
        sourceSize: Qt.size(root.iconSize, root.iconSize)
        source: root.critical ? "../icons/warning.svg" : "../icons/notification.svg"
        color: root.critical ? Colors.urgent : Colors.accent
    }
}
