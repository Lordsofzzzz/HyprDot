# HyprDot

Hyprland dotfiles — the repo lives directly at `~/.config`, no symlink manager needed.

## Screenshots

<p align="center">
  <img src="assets/screenshot-1.png" width="32%" />
  <img src="assets/screenshot-2.png" width="32%" />
  <img src="assets/screenshot-12.png" width="32%" />
</p>
<p align="center">
  <img src="assets/screenshot-4.png" width="32%" />
  <img src="assets/screenshot-3.png" width="32%" />
  <img src="assets/screenshot-7.png" width="32%" />
</p>
<p align="center">
  <img src="assets/screenshot-10.png" width="32%" />
  <img src="assets/screenshot-11.png" width="32%" />
  <img src="assets/screenshot-5.png" width="32%" />
</p>
<p align="center">
  <img src="assets/screenshot-6.png" width="32%" />
  <img src="assets/screenshot-8.png" width="32%" />
  <img src="assets/screenshot-9.png" width="32%" />
</p>

## Prerequisites

- [Hyprland](https://hyprland.org/) (0.55+ for Lua API) — Wayland compositor
- [Quickshell](https://quickshell.org/) — Qt-based Wayland shell (bar, system tray)
- [Alacritty](https://alacritty.org/) — terminal emulator
- `awww` and `awww-daemon` — wallpaper client and daemon
- [grim](https://sr.ht/~emersion/grim/) + [slurp](https://github.com/emersion/slurp) — screenshots
- [wpctl](https://github.com/PipeWire/wireplumber) — audio control
- [brightnessctl](https://github.com/Hummer12007/brightnessctl) — backlight control
- [hyprsunset](https://github.com/hyprwm/hyprsunset) — Night Light in Quick Settings
- [playerctl](https://github.com/altdesktop/playerctl) — MPRIS media control
- [wl-clipboard](https://github.com/bugaevc/wl-clipboard) + [cliphist](https://github.com/sentriz/cliphist) — optional, for background & image clipboard history (`SUPER+C`)
- A [Nerd Font](https://www.nerdfonts.com/) (e.g. FiraCode Nerd Font)

## Install

Clone into `~/.config`:

```bash
git clone git@github.com:Lordsofzzzz/HyprDot.git ~/.config
```

Put images in `~/Pictures/Wallpapers` or set `HYPRDOT_WALLPAPERS` before login.
On first login, use the arrow keys to choose a wallpaper and a palette from
`themes/`. Press Enter to generate the theme files and start the desktop shell.
Escape hides the picker. SUPER+T reopens it. Later logins restore your selection
or open the picker again if restoration fails.

## Workflow

```bash
# Edit configs directly
vim ~/.config/quickshell/Bar.qml

# Commit changes
cd ~/.config
git add .
git commit -m "change something"
git push
```

## What's included

### `hypr/`

Hyprland compositor config in Lua (revived API, not the legacy `hyprlang` format):

- `hyprland.lua` — main entrypoint; `require()`s all modules, `dofile()`s generated colors
- `monitors.lua` — display config (auto-detect, preferred mode, scale 1.0)
- `settings.lua` — core compositor settings (gaps, borders, blur, VRR, cursor, input, NVIDIA workarounds)
- `curves.lua` — 5 bezier curves + 1 spring curve for animations
- `animations.lua` — 18 animation entries (windows, fade, layers, workspaces)
- `keybinds.lua` — all keyboard shortcuts via `hl.bind()` + `hl.dsp.*` API
- `window-rules.lua` — window rules (suppress-maximize, fix xwayland drags, float hyprland-run)
- `autostart.lua` — one-shot startup: launches Quickshell on `hyprland.start`
- `hyprland-colors.lua` — dynamic border colors, generated locally

### `quickshell/`

Custom Wayland shell with system integration. Entry point: [`shell.qml`](quickshell/shell.qml)

```
quickshell/
├── shell.qml              # entry point — wires everything together
├── picker.qml             # standalone first-login and recovery entry point
├── WallpaperPicker.qml    # standalone first-login / recovery wallpaper & palette wrapper
├── Bar.qml                # per-screen top bar fused with Quick Settings & Wallpaper drawers
├── Launcher.qml           # app launcher & inline calculator overlay (SUPER+SPACE)
├── ClipboardMenu.qml      # clipboard history overlay (SUPER+C)
├── PolkitDialog.qml       # native Polkit authentication prompt
├── PowerMenu.qml          # power overlay — lock/suspend/hibernate/reboot/shutdown (SUPER+L)
├── Colors.qml             # color singleton (watches colors.json)
├── colors.json            # generated palette
├── Config.qml             # shared layout, typography, and opacity tokens
├── services/
│   ├── QuickSettings.qml       # unified drawer navigation, shortcuts (SUPER+A, ALT+C)
│   ├── OverlayController.qml   # mutual exclusion and OSD/toast suppression
│   ├── Audio.qml               # PipeWire sinks, sources, mixer streams, and stereo balance
│   ├── BrightnessService.qml   # backlight control and udev monitor
│   ├── Network.qml             # Wi-Fi and ethernet via NetworkManager / nmcli
│   ├── Bluetooth.qml           # BlueZ adapter, scan, pair, trust, and forget
│   ├── Notifications.qml       # notification tracking, history, and Do Not Disturb
│   ├── IdleInhibit.qml         # Keep Awake idle inhibitor and countdown timer
│   ├── NightLight.qml          # hyprsunset temperature and daily schedule
│   ├── MediaPlayback.qml       # MPRIS playback, seek, and player switching
│   ├── Telemetry.qml           # CPU, GPU, RAM, storage, network, and battery monitor
│   ├── Session.qml             # Hyprland workspace and power actions
│   ├── Clipboard.qml           # clipboard history (cliphist + wl-clipboard, native fallback)
│   └── ThemeSelection.qml      # wallpaper and palette discovery / apply
└── components/
    ├── QuickSettingsDrawer.qml # single-surface curved top drawer fused with the top bar
    ├── WallpaperDrawer.qml     # single-surface curved wallpaper & palette strip fused with the top bar
    ├── WallpaperStripContent.qml # shared filmstrip & morphing palette dots UI
    ├── SettingsCard.qml        # Controls view, lazy sub-page loader, dots, and Calendar
    ├── CalendarView.qml        # integrated monthly calendar
    ├── NotificationsView.qml   # notification history view
    ├── SystemPage.qml          # system monitor & resource details (SystemDetails, BatteryPage)
    ├── NetworkPage.qml         # Wi-Fi list, password prompt, and connection management
    ├── BluetoothPage.qml       # Bluetooth device list and management
    ├── AudioPage.qml           # output/input pickers, balance, app mixer, and microphone gain
    ├── NightLightPage.qml      # color temperature slider and daily schedule
    ├── CountdownPage.qml       # duration picker for Keep Awake and Do Not Disturb
    ├── LevelSlider.qml         # 2px hairline slider with hover/drag wave physics
    ├── Workspaces.qml          # workspace indicators — dynamic visibility
    ├── WindowTitle.qml         # active Hyprland window title
    ├── ClockWidget.qml         # date/time display (opens Notifications or Controls)
    ├── AudioWidget.qml         # PipeWire volume and headphone states
    ├── MicMuteWidget.qml       # mic mute indicator (hidden when unmuted)
    ├── BatteryWidget.qml       # UPower battery with charge thresholds
    ├── BluetoothWidget.qml     # adapter state icon (on/connected/off)
    ├── NetworkWidget.qml       # Wi-Fi / ethernet status icon
    ├── Osd.qml                 # on-screen display for volume, mic, brightness
    └── NotificationPopup.qml   # per-screen notification toasts
```

The singleton `Colors.qml` watches `colors.json` so palette changes update the running shell. The OSD is triggered automatically via Pipewire (`VolumeChanged`, `MutedChanged`) for volume/mute/mic, and via `BrightnessService.changed` (udev monitor) for brightness.

**`PowerMenu.qml`** — full-screen overlay with lock, suspend, hibernate, reboot, shutdown, logout. Two-step confirmation for destructive actions. Keyboard-driven (arrows, Enter, Escape).


### `alacritty/`

Terminal config. Colors (background, foreground, cursor, ANSI) come from the generated `colors.toml`.

### `templates/`

`scripts/theme-apply` renders these templates (colors from `themes/<name>/colors.toml`):

| Template | Generates |
|---|---|
| `templates/quickshell.json` | `~/.config/quickshell/colors.json` |
| `templates/alacritty.toml` | `~/.config/alacritty/colors.toml` |
| `templates/hyprland-colors.lua` | `~/.config/hypr/hyprland-colors.lua` |
| `templates/gtk-colors.css` | `~/.config/gtk-3.0/colors.css` |
| `templates/gtk4-colors.css` | `~/.config/gtk-4.0/colors.css` |

### `scripts/`

- `scripts/theme-apply` — `theme-apply <wallpaper> <palette>`, `restore`, `palettes`. Coordinates wallpaper selection, palette rendering, and saved state.
- Palettes live in `~/.config/themes/<name>/colors.toml`. Define all 22 roles as hex colours (for example, `background = "#202020"`). Roles can share a value.
  - Interface colours: `background`, `lighter_background`, `foreground`, `dark_foreground`, `bright_foreground`, `muted`, `accent`, `selection`, `selection_background`, `selection_foreground`.
  - Terminal colours: `red`, `green`, `yellow`, `blue`, `magenta`, `cyan`, plus the `bright_` version of each.
- Wallpapers: `~/Pictures/Wallpapers` (override with `HYPRDOT_WALLPAPERS`).

### Dark mode and icons

Dark or light comes from each palette: set `mode = "dark"` or `"light"` in `themes/<name>/colors.toml`, and `theme-apply` writes it to dconf. The icon theme works the same way: set `icon_theme = "kora"` in the palette. On NixOS this needs `programs.dconf.enable = true`, the `kora-icon-theme` package, and `xdg-desktop-portal-gtk`. Restart Nautilus (`nautilus -q`) after the first login.

### GTK stylesheets

Both `gtk-3.0/gtk.css` and `gtk-4.0/gtk.css` import their generated `colors.css`. GTK 3 uses named theme colors. GTK 4 uses libadwaita CSS variables.


---

## Keybinds

SUPER is the Windows/Mod4 key.

| Key | Action |
|---|---|
| `SUPER+Return` | Open Alacritty |
| `SUPER+Q` | Close focused window |
| `SUPER+F` | Toggle fullscreen |
| `SUPER+E` | Open Nautilus |
| `SUPER+SHIFT+Q` | Logout |
| `SUPER+L` | Toggle power menu |
| `SUPER+SHIFT+L` | Lock screen |
| `SUPER+SPACE` | App launcher & inline calculator (math, percentages, unit conversions) |
| `SUPER+C` | Clipboard history (↑↓ navigate, ↵ copy & close, Del remove, Esc close) |
| `SUPER+A` | Top-bar Quick Settings drawer (also click the status icons; arrows navigate, Space toggles, Enter opens sub-views, Tab switches views, Esc closes) |
| `ALT+C` | Open drawer to Calendar / Notifications (also click the top-bar clock) |
| `SUPER+T` | Top-bar fused wallpaper & palette strip (↑↓ row, ←→ or scroll browse, ↵ apply) |
| `SUPER+S` | Toggle scratchpad (special workspace "magic") |
| `SUPER+SHIFT+S` | Move window to scratchpad |
| `SUPER+V` | Toggle float |
| `SUPER+P` | Pseudo-tile |
| `SUPER+J` | Toggle split |
| `SUPER+1..0` | Switch to workspace N |
| `SUPER+SHIFT+1..0` | Move window to workspace N |
| `Print` | Full screenshot |
| `SUPER+Print` | Region screenshot |
| `SHIFT+Print` | Active monitor screenshot |
| `SUPER+arrow` | Focus direction |
| `SUPER+mouse_down` | Next workspace |
| `SUPER+mouse_up` | Previous workspace |
| `SUPER+click` | Drag window |
| `SUPER+right-click` | Resize window |
| `XF86AudioLowerVolume` / `RaiseVolume` / `Mute` | Volume control |
| `XF86AudioMicMute` | Toggle mic mute |
| `XF86AudioPlay` / `Pause` / `Next` / `Prev` | Media playback (playerctl) |
| `XF86MonBrightnessDown` / `Up` | Backlight control |

### Quick settings

Open with `SUPER+A`, `ALT+C`, or by clicking the top-bar clock or status icons.
The drawer emerges seamlessly from the top bar with Quick Settings on the left
and the monthly Calendar pinned on the right (`[` / `]` shift months, `0` or
`Home` jumps back to today).

Keyboard controls are uniform across every view:
- **`Up` / `Down`** move between rows (wrapping on the main Controls view).
- **`Left` / `Right`** step toggles or adjust sliders; **`Left`** goes back on sub-pages.
- **`Space`** toggles ON/OFF, mutes sliders, connects/disconnects devices, or dismisses notifications.
- **`Enter`** opens a control's second view (or selects an item when there is no deeper view).
- **`Tab`** cycles top-level views (**Controls** · **Notifications** when unread · **System**), also clickable via the bottom dots.
- **`Escape`** goes back or closes the drawer.

Switch to **System** with `Tab`, the bottom dots, or by right-clicking the
top-bar status icons. Select **Battery** (or click the top-bar battery icon
directly) for charge status, health, charge limit, cycle count, estimated time
and power when available. The Battery row shows watts flowing into (+) or out
of (−) the battery and graphs the last 30 seconds while open.

The monitor samples once per second while open. Waveforms show the last
30 seconds. Each detected Intel, AMD or NVIDIA DRM card gets its own row.
Intel awake time measures time outside RC6 deep sleep. AMD utilization,
temperature and VRAM depend on driver support. NVIDIA readings require
`nvidia-smi` and an active GPU. CPU temperature uses thermal zones or
supported hardware sensors. Battery readings require UPower.
Storage covers the home filesystem. Network rates combine physical interfaces.

Select a resource row or the network speeds (`Enter` / `Right`) to open its
details. `Left` or `Escape` returns to the overview. CPU usage is grouped by
physical core. GPU details include VRAM, power and clocks when available.
The network graph shows download speed. Storage I/O uses the backing device
counters. Advanced readings are collected only for the selected resource.

Click or press `Space` on the coffee cup for Keep Awake or the moon for Do Not
Disturb. Right-click or press `Enter` on either icon to choose 15 minutes,
30 minutes, 1 hour, 2 hours or **Until turned off** (selecting the active
duration or **Turn off** disables it). Both timers keep running after the
drawer closes and reset when QuickShell restarts. Keep Awake pauses idle
locking and screen blanking and shows a filled cup in the top bar while active.

Click or press `Space` on the sunset to toggle Night Light. Right-click or
press `Enter` to adjust the temperature (2500–6500 K) or enable **Daily
schedule**. Edit the start and end in local 24-hour time and press Enter. The
default window is 20:00–07:00. A manual toggle lasts until the next scheduled
change. QuickShell saves the schedule and temperature in
`~/.config/hyprdot-night-light.ini` and starts hyprsunset on demand, so leave
it out of autostart.

Full-width Volume and Brightness sliders sit beneath the five quick toggles.
Click the volume icon (or press `Space`/`m` on the slider) to mute or unmute.
Right-click the volume icon or press `Enter` on the Volume slider to open
**Audio**: output selection, stereo balance (with **Center** reset), the
per-app **Mixer**, **Microphone** gain, and **Inputs ›** (live input meter
disconnects when muted or closed).

The Wi-Fi list shows signal strength and connection status. `Space` connects or
disconnects; `Enter` or `Right` opens connection details (**Forget** /
**Confirm forget**, IPv4 address via nmcli) on saved networks. Selecting a new
protected network prompts for its password. New enterprise networks require
setup outside Quick Settings.

Right-click or press `Enter` on Bluetooth and select **Scan** to find nearby
devices (stops after 30 seconds or when leaving). `Space` connects,
disconnects, or pairs; `Enter` or `Right` on a paired device opens trust and
forget management. Devices requiring a PIN or passkey need a Bluetooth pairing
agent.

The inline media row appears whenever an MPRIS player is active (and stays
visible when paused so you can resume playback). Scroll over the title to
switch players or click it to raise the player if supported. For seekable
tracks, drag or scroll the seek bar, press `Space` to play/pause, or use
`Left` / `Right` for duration-adaptive seeking (`5s`–`30s` taps, `Shift` for
`15s`–`2m` jumps, and hold-to-accelerate on long videos).
