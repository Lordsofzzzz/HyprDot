import QtQuick
import "../"

TextInput {
    required property string time
    required property string other
    signal committed(string value)
    inputMask: "99:99"
    text: time
    font.family: "Inter"
    font.pixelSize: Config.smallFontSize
    color: activeFocus ? Colors.accent : Colors.fg
    activeFocusOnTab: true
    selectByMouse: true
    onActiveFocusChanged: {
        if (activeFocus) selectAll()
        else if (/^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(text) && text !== other) committed(text)
        else text = time
    }
    onAccepted: nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
}
