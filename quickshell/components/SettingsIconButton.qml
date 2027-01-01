import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Controls.impl
import ".."

AbstractButton {
    id: key

    required property string symbol
    property color tint: Colors.fg
    property int iconSize: 20
    property string detail: ""
    property string contextHint: ""
    signal contextRequested()

    Accessible.description: detail

    TapHandler {
        enabled: key.contextHint !== ""
        acceptedButtons: Qt.RightButton
        onTapped: key.contextRequested()
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space) {
            if (enabled) click()
            event.accepted = true
        } else if (key.contextHint !== "" && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                || event.key === Qt.Key_Menu
                || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))) {
            key.contextRequested()
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (enabled) click()
            event.accepted = true
        } else {
            event.accepted = false
        }
    }

    implicitWidth: 36
    implicitHeight: 32
    opacity: enabled ? 1 : 0.35

    HoverHandler {
        enabled: key.enabled
        cursorShape: Qt.PointingHandCursor
    }

    background: Item {
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: key.visualFocus ? 12 : 0
            height: 2
            radius: 1
            color: Colors.accent
            opacity: key.visualFocus ? 1 : 0
            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 100 } }
        }
    }

    contentItem: Item {
        IconImage {
            anchors.centerIn: parent
            sourceSize: Qt.size(key.iconSize, key.iconSize)
            source: "../icons/" + key.symbol + ".svg"
            color: (key.hovered || key.visualFocus) && key.tint === Colors.dim ? Colors.fg : key.tint
            opacity: key.hovered || key.visualFocus ? 1.0 : (key.tint === Colors.accent ? 0.9 : 0.72)
            Behavior on color { ColorAnimation { duration: 100 } }
            Behavior on opacity { NumberAnimation { duration: 100 } }
        }
    }
}
