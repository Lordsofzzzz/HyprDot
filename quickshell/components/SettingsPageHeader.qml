import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import ".."

RowLayout {
    id: header

    required property string title
    property string subtitle: ""
    property string actionText: ""
    property bool actionAccent: true
    signal backRequested()
    signal actionClicked()
    signal moveDown()

    function focusBack(reason) {
        backBtn.forceActiveFocus(reason ?? Qt.OtherFocusReason)
    }

    Layout.fillWidth: true
    spacing: 0

    SettingsIconButton {
        id: backBtn
        symbol: "back"
        iconSize: 16
        implicitWidth: 24
        Layout.leftMargin: -9
        tint: Colors.dim
        text: "Back"
        Keys.onDownPressed: header.moveDown()
        Keys.onLeftPressed: header.backRequested()
        Keys.onRightPressed: if (actionBtn.visible && actionBtn.enabled) actionBtn.forceActiveFocus(Qt.TabFocusReason)
        onClicked: header.backRequested()
    }

    Text {
        Layout.fillWidth: true
        text: header.title
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        font.weight: Font.Medium
        color: Colors.fg
    }

    Text {
        visible: header.subtitle !== ""
        text: header.subtitle
        textFormat: Text.PlainText
        color: Colors.dim
        font.family: "Inter"
        font.pixelSize: Config.tinyFontSize
    }

    AbstractButton {
        id: actionBtn
        visible: header.actionText !== ""
        text: header.actionText
        HoverHandler {
            enabled: actionBtn.enabled
            cursorShape: Qt.PointingHandCursor
        }
        Keys.onDownPressed: header.moveDown()
        Keys.onLeftPressed: backBtn.forceActiveFocus(Qt.BacktabFocusReason)
        Keys.onReturnPressed: if (enabled) click()
        Keys.onEnterPressed: if (enabled) click()
        background: null
        contentItem: Text {
            text: actionBtn.text
            textFormat: Text.PlainText
            font.family: "Inter"
            font.pixelSize: header.actionAccent ? Config.smallFontSize : Config.tinyFontSize
            color: header.actionAccent
                ? (actionBtn.hovered || actionBtn.visualFocus ? Colors.fg : Colors.accent)
                : (actionBtn.hovered || actionBtn.visualFocus ? Colors.accent : Colors.dim)
            Behavior on color { ColorAnimation { duration: 100 } }
        }
        onClicked: header.actionClicked()
    }
}
