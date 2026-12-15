# HyprDot backend review

Reviewed 2026-12-13 against the working tree at 0215201 including the three local Bluetooth changes. Numbers follow the review checklist. Line numbers refer to this snapshot. Findings remain open unless marked verified or resolved. Static review identifies code paths. Live checks below still need a desktop session. No performance measurements were taken.

## Bar components

| # | Source under quickshell | Finding and next check |
|---|---|---|
| 1 | components/BluetoothWidget.qml 10–19 | Low. Power comes from the default adapter but connections span [all adapters](https://quickshell.org/docs/v0.2.1/types/Quickshell.Bluetooth/Bluetooth/). With two adapters, connect only the secondary one. Decide whether to scope both values to the default or aggregate both. |
| 2 | components/NetworkWidget.qml 10–17 | Low. The first connected device wins. Every non-Wi-Fi type maps to Ethernet. Check both enumeration orders with wired and wireless active. Choose a priority and explicitly match [DeviceType.Wired](https://quickshell.org/docs/master/types/Quickshell.Networking/DeviceType/). This indicates link state only. |
| 3 | components/AudioWidget.qml 12–27 | Low. A missing sink falls back to the low-volume icon. Bluetooth detection and volume thresholds are duplicated in Osd.qml 29–41. Test disconnect, mute and Bluetooth handoff before sharing the icon logic. |
| 4 | components/MicMuteWidget.qml 12–15 | No defect found. The muted indicator waits for a ready source. PipeWire tracking for both audio widgets lives in Osd.qml 51–53. Preserve it if making the OSD optional. Check switching microphones while muted. |
| 5 | Top bar brightness | Retired the bar widget and its wheel handler. Quick Settings and keyboard shortcuts still control brightness. |
| 6 | components/BatteryWidget.qml 10–39 | Low. Missing display device maps to urgent 0% and the row stays visible. Hide the row when no battery is present. Test a desktop and a laptop at low charge. |
| 7 | components/ClockWidget.qml 11–14, 51–55 | No defect found. Minute clock and a signal to #20. Check midnight and click toggling on both monitors. |
| 8 | components/Workspaces.qml 19–27, 55–57 | Low. Global focus bypasses the monitor filter. Focus workspace 5 on one monitor and inspect both bars. If local focus is intended, use each monitor's active workspace. Test rapid clicks while the shared hyprctl process is busy. |
| 9 | components/WindowTitle.qml 6–14 | Low. The global active title appears on every bar. Confirm intended scope with #8. Set Text.PlainText if titles containing markup should display literally. |
| 10 | Bar.qml 65–91 | No definite defect found. Tray items use native activation and right-click menus. Check menu-only items and menu position on a scaled secondary display. |

## Panels and overlays

| # | Source under quickshell | Finding and next check |
|---|---|---|
| 11 | components/Osd.qml 58–81 | Fixed in BrightnessService. Initial and duplicate readings no longer trigger the brightness overlay. |
| 12 | components/NotificationPopup.qml 175–183 | Fixed in working tree. Server advertises plain text, matching popup and history. |
| 13 | components/NotifIcon.qml 18–22, 38–50 | Fixed. The fallback stays visible until the app icon loads. Verified a missing absolute path offscreen. |
| 14 | CalendarPanel.qml 376–377 | Fixed in working tree. History preserves literal angle brackets and folds newlines into spaces. |
| 15 | PowerMenu.qml 71–88, 118–156, 200–206 | Low. Confirmation and repeat protection are present. Command failure closes the panel and goes only to logs. Test with a stub returning failure and surface the error. No power actions executed. |
| 16 | Launcher.qml 94–145, 213–222 | Low. Input edits reset selection, but removing applications externally can leave the index beyond the results. Launch safely returns on a missing entry. Clamp when results shrink. Test removing the last selected app in a fixture. |
| 17 | WallpaperPicker.qml and picker.qml | Fixed in working tree. The shared picker previews curated colors without generated files. Loading blocks submission and reports errors after five seconds. |

## Shared services and core

| # | Source under quickshell | Finding and next check |
|---|---|---|
| 18 | services/BrightnessService.qml | Fixed for scroll writes. Successful writes restart the 50 ms debounce. Direct udevadm exits are logged. External changes still depend on the watcher. |
| 19 | services/NotificationService.qml 137–147 | Fixed in working tree. Zero disables expiry. Negative and positive timeout handling unchanged. Replacement during fade remains a separate live check. |
| 20 | services/Panels.qml 7–13 | No defect found. Calendar visibility suppresses all toasts globally. Expiry continues while hidden. Check transient messages during an open calendar since they also skip history. |
| 21 | Bar.qml 37–69 | Low. Independent side layouts have no boundary at the centered clock. Check narrow outputs with ten workspaces, a long title and many tray items. Limit side widths if overlap occurs. |
| 22 | Config.qml 6–32 | No defect found. Shared constants depend on generated Colors.qml. Active notification limit is five. Test overflow with six messages including a persistent one. |
| 23 | shell.qml 18–35 | No defect found in service wiring. One notification service feeds history and popups. Bars are per screen, but overlays are single instances. Check output selection and display hotplug. |

The [notification protocol](https://specifications.freedesktop.org/notification-spec/latest/protocol.html) distinguishes zero from the server default. [Quickshell documentation](https://quickshell.org/docs/v0.2.1/types/Quickshell.Services.Notifications/Notification/) describes seconds, while the [upstream implementation](https://github.com/quickshell-mirror/quickshell/blob/master/src/services/notifications/notification.cpp) assigns the incoming timeout directly. Verify the installed build with separate normal notifications requesting 0, -1 and 3000 ms before changing units. Keep the pointer away from the popup during tests.

## Scripts and Hyprland

| # | Source | Finding and next check |
|---|---|---|
| 24 | scripts/theme-apply | Fixed in working tree. Missing state returns failure to autostart. Palette previews include foreground, background and accent. The script no longer launches Quickshell. |
| 25 | scripts/hyprlock-battery 4–10 and templates/hyprlock.conf 81 | Low. Only the first BAT device contributes, unlike the bar's aggregate display. An unreadable capacity can produce a blank percentage. Validate input and check a dual-battery machine. The template also hardcodes ~/.config while #24 supports XDG_CONFIG_HOME. |
| 26 | hypr/autostart.lua and hypr/keybinds.lua | Fixed in working tree. Autostart waits for restore or standalone selection before starting the full shell. Check SUPER+T and focus on a live login. |

## Verification log and handoff

- Completed static review of all 26 entries covering 22 tracked QML files. No live configuration or application code changed during review.
- Both Bash scripts passed bash -n. Tests used temporary config and cache directories with awww, hyprctl, dconf, pgrep and setsid stubbed. No real desktop commands ran in the test.
- All four palettes rendered with a wallpaper path containing spaces and an ampersand. Valid restore requested shell startup. Empty state returned successfully without a launch, as documented in README.md 43–52.
- After moving the saved file, restore failed before any stub ran despite a populated Colors.qml. An unresolved template placeholder was rejected and the previous selection remained in the cache.
- Quickshell, qmllint and a Lua compiler were unavailable in the review shell. Desktop behavior, performance, notifications and hardware remain unverified.
- Notification checks for #12, #14 and #19 passed in Node using the extracted bindings. Covered zero, negative, positive, hover, closing and critical cases plus literal angle brackets and multiline history. QML runtime testing remains pending.

### Brightness follow-up (#5, #11, #18)

Node tests of extracted QML handlers passed for startup at zero, repeated and invalid readings, changes back to zero, queued wheel steps and successful versus failed writes. Live hardware and watcher exit logging remain untested. No automatic restart or polling. Wheel sensitivity remains unchanged.

### Picker verification (#17, #24, #26)

Found Quickshell 0.3.2, Qt tools and Lua in the host Nix store. Bash and Lua syntax checks passed. Ran the autostart shell block against a temporary config with wallpaper, dconf, Hyprland and full shell commands stubbed. Quickshell ran the picker offscreen with a Qt Window substituted for the Wayland panel and shortcuts removed. First login previewed the first palette, applied the second on confirmation and generated Colors.qml. Normal restore skipped the picker. Moving the wallpaper reopened the picker with the saved palette highlighted. Missing and stalled palette scripts reported errors. Missing images produced no saved selection.

The offscreen environment lacked IPC and font configuration. qmllint could not resolve the Quickshell panel backend, global shortcut and local singleton metadata. Live Wayland display, focus, shortcuts and the full desktop handoff remain unverified.

### Palette reapplication

All four bundled palettes generated six outputs each in isolated repo and live configs with desktop commands stubbed. The live Ash files matched the repo render. After editing the active Turquoise accent in a temporary copy and selecting Turquoise again, the previous live script updated Hyprlock but left both GTK files and Quickshell stale until restore. The live script now matches the repo version, which refreshes all affected files.

### Shell icon consistency

Quick Settings uses 20 themed SVGs. Speaker mute now uses the same diagonal slash as Wi-Fi off, Bluetooth off and microphone mute. Verified the main slider and mixer offscreen with simulated streams. The OSD now shares the same SVGs with extra variants for headphones, volume and brightness. All nine OSD states rendered offscreen with simulated inputs. The bar now uses themed SVGs for status icons and shows a text-only clock and date. An outlined fan distinguishes disconnected Wi-Fi from a disabled radio. Verified 15 status variants and seven battery examples offscreen.

The notification bell and warning SVGs replace the last Phosphor glyphs. Power actions use themed SVGs with no individual button backgrounds. Launcher search and Return now use themed SVGs. Calendar navigation uses text chevrons. Application and tray artwork should retain their native identities. Reviewed repo and live QML, without exercising hardware transitions.

### Bluetooth management

Simulated devices passed discovery, pairing, cancellation, trust and confirmed removal checks. Closing the panel required explicitly stopping the scan timer. Verified cleanup on close and with an accelerated timeout. Physical pairing and PIN prompts remain untested.

### Saved Wi-Fi networks

QuickShell handles forgetting saved networks. The connected network reads IPv4 once via nmcli when details open. Verified the address view against NetworkManager. Tested confirmation, cancellation and removal with a simulated network and reran the Bluetooth checks.

### Stereo balance and audio routing

Verified channel order on the live PipeWire output without writing volume. Simulated reversed channels, full pan, centering, silence, mono and switching between two outputs. Balance only applies to stereo front-left and front-right pairs.

### Media seeking

Offscreen Qt input tests with a simulated player covered clicking, dragging, keyboard seeking, unknown duration and non-seekable streams. Changing tracks during a drag initially left a stale thumb position. Verified that release now restores the new track position without seeking.

A simulated loss of seek capability, position support or duration after a click hid the bar. Retaining duration for the last seek on the same player and track kept it visible through all three conditions. Five subsequent seeks passed. The exact signal change in Zen remains unconfirmed.

### Night Light

Verified host hyprsunset 0.4.0 and live shell reload. Offscreen tests used stand-in commands to verify toggle, temperature updates and re-enabling at the chosen temperature. Actual display warmth remains untested.

### Battery details

UPower reports health on the physical battery as a percentage, while the display device supplies aggregate charge as a fraction. The page reads the optional charge threshold and cycle counter from sysfs when opened. Verified the rendered values against BAT1 and tested battery and adjacent clicks plus Back offscreen. The live shell reloaded successfully.

The Quick Settings battery shortcut shares status and icon selection with the top bar. Verified the percentage, opening the Battery page and returning focus with real UPower data offscreen.

Review follow-up. Pending charge now uses the level icon while the charging bolt is reserved for active charging. Verified focus on Back and return to the battery shortcut. All changed QML files parsed with qmlformat. Rechecked simulated Bluetooth, saved Wi-Fi and media seeking after cleanup.

### System monitor

Checked actual CPU, Intel RC6, NVIDIA, memory, storage and network counters offscreen. Intel awake time includes idle time outside deep sleep. Simulated 40 samples and verified the 30-second window, suspended GPU state, both mouse buttons, Shift+F10 and unload on Back. The live shell reloaded successfully.

### Resource details

Verified all six pages offscreen using host readings, including NVIDIA power, clocks and VRAM, per-core CPU deltas, disk counters and network interface data. Back and Escape returned to the selected row with history retained. The sampler omits advanced fields outside their page. Network totals combine physical interfaces and the graph follows download throughput.

Navigation flicker came from the panel shrinking before the first detail sample. CPU measured 378 → 217 → 371 px. With StackLayout the panel stayed at 378 px across all six resources and Back in offscreen tests with host data.

### Quick Settings navigation sizing

Measured the loader and rendered frames across Settings. Measuring the destination layout before switching prevents a transient 184 px device-list height. Battery now reads its two local sysfs values before first layout, removing the 206 → 241 px jump. Verified with host data offscreen, simulated Wi-Fi and Bluetooth subviews, changing media, two and three mixer streams, and all six resource views. Actual content changes such as new scan results can still resize lists.

### Settings crossfade

Removed the crossfade and animated resize after testing. Page switches are instant. Destination measurement and stable resource page sizing remain in place.

### System shortcut

The waveform replaces the battery tile in Quick Settings. One click opens System, where the Battery row reuses the top-bar details view. Verified navigation, charge percentage and health offscreen with UPower.

### Battery power

Verified the live On hold state and simulated both directions at 12.4 W. The graph samples UPower while Battery details are visible.

### Resource monitor portability

Replaced fixed GPU rows with DRM detection for Intel, AMD and NVIDIA. Settings reads the inventory before System opens to keep the panel height stable. Temperature falls back to CPU thermal zones and coretemp, k10temp or zenpower. Missing detail readings are omitted.

Verified live Intel and NVIDIA readings, stable panel height and navigation through seven resources offscreen. Simulated a single AMD GPU, a second suspended AMD card, k10temp and missing DRM and thermal paths. AMD hardware remains unverified. Both live QuickShell instances reloaded successfully.

Keyboard focus uses the accent colour on resource labels and network rates. The full-row fill is gone.

### Quick Settings timers, Night Light and microphone

Keep Awake and Do Not Disturb share TimedToggle and use separate deadlines outside the panel. Checked independent expiry, manual cancellation, indefinite mode and mouse and keyboard selection. Tested overnight and daytime schedule boundaries, invalid and equal time rejection, and saved preferences across restarts with a mock hyprsunset. A private PipeWire server supplied a synthetic input. Peak monitoring connected only on Audio input, disconnected on mute, resumed on unmute and disconnected on Back.
