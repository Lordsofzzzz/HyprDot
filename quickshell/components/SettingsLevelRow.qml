import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
    id: level

    required property string symbol
    required property string label
    property int percent: 0
    property bool interactive: false
    property string detail: ""
    property string contextHint: ""
    signal setLevel(int value)
    signal toggledMute()
    signal contextRequested()
    signal moveUp()
    signal moveDown()

    function focusSlider() {
        sliderControl.forceActiveFocus(Qt.TabFocusReason)
    }

    spacing: 16

    SettingsIconButton {
        id: iconBtn
        symbol: level.symbol
        text: level.label
        detail: level.detail
        contextHint: level.contextHint
        enabled: level.interactive
        opacity: 1
        Keys.onUpPressed: level.moveUp()
        Keys.onDownPressed: level.moveDown()
        Keys.onRightPressed: sliderControl.forceActiveFocus(Qt.TabFocusReason)
        onClicked: level.toggledMute()
        onContextRequested: level.contextRequested()
    }

    LevelSlider {
        id: sliderControl
        Accessible.name: level.label
        from: level.interactive ? 0 : 1
        value: level.percent
        Keys.onUpPressed: level.moveUp()
        Keys.onDownPressed: level.moveDown()
        Keys.onPressed: event => {
            if (level.interactive && (event.key === Qt.Key_M || event.key === Qt.Key_Space)) {
                level.toggledMute()
                event.accepted = true
            } else if (level.contextHint !== "" && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    || event.key === Qt.Key_Menu
                    || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))) {
                level.contextRequested()
                event.accepted = true
            } else {
                event.accepted = false
            }
        }
        onMoved: level.setLevel(Math.round(value))
    }
}
