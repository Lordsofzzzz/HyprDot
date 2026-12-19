# HyprDot

Hyprland dotfiles — the repo lives directly at `~/.config`, no symlink manager needed.

## Screenshots

<p align="center">
  <img src="assets/screenshot-1.png" width="32%" />
  <img src="assets/screenshot-2.png" width="32%" />
  <img src="assets/screenshot-3.png" width="32%" />
</p>
<p align="center">
  <img src="assets/screenshot-4.png" width="32%" />
  <img src="assets/screenshot-5.png" width="32%" />
  <img src="assets/screenshot-6.png" width="32%" />
</p>
<p align="center">
  <img src="assets/screenshot-7.png" width="32%" />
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
├── WallpaperPicker.qml    # shared wallpaper and palette selector
├── Bar.qml                # per-screen panel window (anchored top bar)
├── Colors.qml             # color singleton
├── colors.json            # generated palette
├── Config.qml             # hardcoded singleton (spacing, fonts, maxNotifications)
├── PowerMenu.qml          # power overlay — lock/suspend/hibernate/reboot/shutdown (SUPER+L)
├── services/
│   ├── BrightnessService.qml  # brightness singleton — udev monitor
│   └── NotificationService.qml # notification tracking, history and Do Not Disturb
└── components/
    ├── Workspaces.qml     # workspace indicators — dynamic visibility
    ├── WindowTitle.qml    # active Hyprland window title
    ├── ClockWidget.qml    # date/time display
    ├── AudioWidget.qml    # PipeWire volume and headphone states
    ├── MicMuteWidget.qml  # mic mute indicator (hidden when unmuted)
    ├── BatteryWidget.qml  # UPower battery with charge thresholds
    ├── BluetoothWidget.qml# adapter state icon (on/connected/off)
    ├── NetworkWidget.qml  # Wi-Fi / ethernet status icon
    ├── Osd.qml            # on-screen display for volume, mic, brightness
    └── NotificationPopup.qml # per-screen notification toasts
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
| `SUPER+A` | Centered quick settings (also click the status icons, use arrows to navigate and Escape to close) |
| `SUPER+T` | Wallpaper + palette picker (↑↓ row, ←→ scroll, ↵ apply) |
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

Open with `SUPER+A` or click the status icons. Scroll over any slider to
adjust it. Right-click the speaker, microphone, Bluetooth or Wi-Fi icon to
choose a device or network. With keyboard focus on an icon, use
`Shift+F10` or the Menu key. Use arrows and Enter to select, then Escape to
go back or close the panel.

Click the activity waveform beside Night Light to open System. Select Battery
for charge status, health, charge limit, cycle count, estimated time and power
when available. The top-bar battery opens the same details directly.
The Battery row shows watts flowing into (+) or out of (−) the battery.
Battery details graph the last 30 seconds of readings while open.

The monitor samples once per second while open. Waveforms show the last
30 seconds. Each detected Intel, AMD or NVIDIA DRM card gets its own row.
Intel awake time measures time outside RC6 deep sleep. AMD utilization,
temperature and VRAM depend on driver support. NVIDIA readings require
`nvidia-smi` and an active GPU. CPU temperature uses thermal zones or
supported hardware sensors. Battery readings require UPower.
Storage covers the home filesystem. Network rates combine physical interfaces.

Select a resource row or the network speeds to open its details. Back or
Escape returns to the overview. CPU usage is grouped by physical core.
GPU details include VRAM, power and clocks when available. The network
graph shows download speed. Storage I/O uses the backing device counters.
Advanced readings are collected only for the selected resource.

Click the coffee cup for Keep Awake or the moon for Do Not Disturb.
Right-click either icon to choose 15 minutes, 30 minutes, 1 hour, 2 hours
or **Until turned off**. Hover to see the remaining time. Both timers keep
running after Settings closes and reset when QuickShell restarts.
Keep Awake pauses idle locking and screen blanking. The top bar shows a
filled cup while active. Manual locking still works.

Click the sunset to toggle Night Light. Right-click to adjust the temperature
(2500–6500 K) or enable **Daily schedule**. Edit the start and end in local
24-hour time and press Enter. The default window is 20:00–07:00. A manual
toggle lasts until the next scheduled change. QuickShell saves the schedule
and temperature in `~/.config/hyprdot-night-light.ini` and starts hyprsunset
on demand, so leave it out of autostart.

Speaker volume and microphone gain sit side by side above the brightness
slider. Click either audio icon to mute or unmute it. Right-click the
speaker to open output selection and the per-app mixer. Apps with multiple
playback streams can appear more than once.
Right-click the microphone to select an input and see its live level.
The meter disconnects when the microphone is muted or you leave Audio input.
Device lists open on the current default and stay open after selection.
Stereo outputs include a balance slider. **Center** restores both channels
to the louder channel’s level. At zero volume, raise the volume first.

The Wi-Fi list shows signal strength and connection status. Select a new
protected network, enter its password and press Enter. Escape cancels.
New enterprise networks require setup outside Quick Settings.
Use the chevron or Right arrow on a saved network to see security and signal
strength. The connected network also shows its IPv4 address via nmcli.
Select **Forget**, then **Confirm forget** to remove the saved connection.

Right-click Bluetooth and select **Scan** to find nearby devices. Scanning
stops after 30 seconds or when you leave the list. Select an unpaired
device to pair, or select it again while pairing to cancel. Devices that
require a PIN or passkey need a Bluetooth pairing agent.

Select a paired device to connect or disconnect. Use its chevron or the
Right arrow key to manage trust or forget the device. Forget requires a
second click to confirm.

The media row appears when a player is available. Scroll over the title to
switch players or click it to raise the player if supported.
For seekable tracks with a known duration, click or drag the bar below the
controls. Hover to see elapsed and total time. Arrow keys seek by one second
when the bar has focus.
