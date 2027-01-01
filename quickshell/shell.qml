//@ pragma UseQApplication
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import "components"
import "services"
import "."

ShellRoot {
    Component.onCompleted: NightLight.applySchedule()
    Osd {}
    NotificationPopup {}

    PowerMenu {}
    Launcher {}
    ClipboardMenu {}
    PolkitDialog {}
    WallpaperPicker {}

    Variants {
        model: Quickshell.screens
        Bar {
            screen: modelData
        }
    }
}
