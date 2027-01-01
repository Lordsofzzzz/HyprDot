# HyprDot Domain Glossary

Shared vocabulary for the shell's device, media, and overlay modules.

- **Network**: Deep module owning Wi-Fi and Ethernet status, bar and Quick Settings tile symbols, network list filtering, WPA/WPA2/SAE password prompt and retry state, saved-network management, IPv4 lookup, and two-step forget confirmation.
- **Bluetooth**: Deep module (`Bluetooth.qml` + `bluetooth.mjs` + `scripts/bluetooth-agent`) owning adapter power, bar and Quick Settings tile symbols, discovery scan lifecycle, paired and nearby device listing, battery formatting, on-demand pairing gated on an EOF-safe BlueZ Agent1 readiness protocol, trust toggling, and two-step forget confirmation.
- **Audio**: Deep module owning default output and input PipeWire devices, volume and mute controls, icon and OSD feedback formatting, output and input device routing, stereo balance math, live microphone input peak level, and per-application output mixer streams.
- **MediaPlayback**: Deep module owning MPRIS player selection and cycling, transport state, seek-capability drop recovery, drag-commit guards, and playback timestamp formatting.
- **Telemetry**: Deep module owning system resource sampling (CPU, GPUs, memory, storage, network), battery status and sysfs attributes (charge limit, cycle count, health, remaining time), unified 30-second rolling history, unit formatting, and overview/detail row projection over the `system-stats` JSON snapshot seam and UPower adapter.
- **ThemeTransaction**: Deep shell module (`scripts/theme-apply`) owning 22-role palette validation, template rendering, `flock` serialization, staging, atomic publish, rollback, and saved-state persistence over an injectable desktop side-effect adapter (`THEME_ADAPTER`).
- **ThemeSelection**: Deep Quickshell module (`ThemeSelection.qml` + `themeSelection.mjs`) owning theme/wallpaper path resolution, JSON palette loading, async wallpaper/palette restore reconciliation, and apply/warning outcome handling for `WallpaperPicker.qml`.
- **OverlayController**: Deep module (`OverlayController.qml` + `overlayController.mjs`) owning active overlay identity, mutual exclusion across all five overlays, clicked/focused monitor routing, and OSD/toast suppression predicates.
- **Clipboard**: Deep module (`services/Clipboard.qml` + `services/clipboard.mjs`) owning clipboard history parsing, kind classification (text, code, URL, hex color, image), search ranking, lazy thumbnail caching, copy/remove/wipe actions over `cliphist` + `wl-clipboard` with an automatic `Quickshell.clipboardText` fallback, rendered by `ClipboardMenu.qml`.
- **Polkit**: Native authentication agent overlay (`PolkitDialog.qml` + `services/polkit.mjs`) wrapping `Quickshell.Services.Polkit` (`PolkitAgent` + `AuthFlow`) with prompt formatting, identity cycling, reveal toggle, status resolution, and HyprDot glass UI.
- **OverlayWindow**: Deep overlay host module (`OverlayWindow.qml`) wrapping `PanelWindow`, `WlrLayershell`, `HyprlandFocusGrab`, `GlobalShortcut`, and safe monitor-routed show/dismiss lifecycle.
- **IdleInhibit**: Deep module (`IdleInhibit.qml`) owning session keep-awake state and timed countdown over an internal `TimedToggle`.
- **Notifications**: Deep module (`Notifications.qml` + `notifications.mjs`) owning active toast lifecycle, notification history, replacement coalescing, eviction, hover-paused expiry, and timed Do Not Disturb over the DBus `NotificationServer` and `IpcHandler` adapter seam.
- **Session**: Deep module (`Session.qml` + `session.mjs`) owning power action execution (unifying logout with `hyprshutdown || hyprctl dispatch exit`) and Hyprland workspace focus dispatch.
- **NightLight**: Singleton (`NightLight.qml`) managing `hyprsunset` color temperature and persistence over `session.mjs`'s midnight-wrapping schedule check.
- **BrightnessService**: Singleton (`BrightnessService.qml`) tracking backlight changes via `brightnessctl` and `udevadm`, emitting normalized OSD feedback signals.
- **Top Bar**: Persistent edge surface (`Bar.qml`) displaying status widgets and hosting the unified curved Quick Settings drawer in one Wayland surface.
- **Quick Settings**: Deep navigation module (`services/QuickSettings.qml` + `services/quickSettings.mjs`) owning the drawer's open/page state and `quicksettings`/`calendar` global shortcuts, rendered inside `QuickSettingsDrawer.qml` + `SettingsCard.qml` alongside `CalendarView.qml` and `NotificationsView.qml`.
- **OSD**: Transient on-screen display (`Osd.qml`) reflecting volume, microphone mute, and brightness feedback when Quick Settings is closed.
