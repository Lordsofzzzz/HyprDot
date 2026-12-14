import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../"

Slider {
    id: slider
    readonly property bool centered: from < 0
    Layout.fillWidth: true
    implicitHeight: 34
    padding: 4
    ToolTip.visible: hovered || pressed || visualFocus
    ToolTip.text: centered && !value ? "Center" : Math.abs(Math.round(value)) + "%" + (centered ? (value < 0 ? " left" : " right") : "")
    to: 100
    wheelEnabled: true
    stepSize: 1
    background: Rectangle {
        x: slider.leftPadding
        y: (slider.height - height) / 2
        width: slider.availableWidth
        height: 2
        color: Config.glassBorder
        Rectangle {
            x: slider.centered ? parent.width * Math.min(0.5, slider.visualPosition) : 0
            width: parent.width * Math.abs(slider.visualPosition - (slider.centered ? 0.5 : 0))
            height: parent.height
            color: Colors.accent
        }
    }
    handle: Rectangle {
        visible: slider.centered || slider.hovered || slider.pressed || slider.visualFocus
        width: 8; height: 8; radius: 4
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        y: (slider.height - height) / 2
        color: slider.visualFocus || slider.pressed ? Colors.accent : Colors.fg
    }
}
