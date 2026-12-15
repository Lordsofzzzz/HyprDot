//@ pragma UseQApplication
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Services.Notifications
import Quickshell.Wayland
import Quickshell.Widgets
import "components"
import "services"
import "."

ShellRoot {
    Component.onCompleted: NightLight.applySchedule()
    Osd {}
    NotificationService { id: notificationService }
    NotificationPopup { notifications: notificationService }

    CalendarPanel { notifs: notificationService }
    PowerMenu {}
    QuickSettings { notifs: notificationService }
    Launcher {}
    WallpaperPicker {}

    Variants {
        model: Quickshell.screens
        Bar {
            screen: modelData
        }
    }
}
