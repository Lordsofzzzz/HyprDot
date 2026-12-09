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
- [Quickshell](https://quickshell.org/) — Qt-based Wayland shell (bar, launcher, system tray)
- [Alacritty](https://alacritty.org/) — terminal emulator
- [swww](https://github.com/LGFae/swww) — wallpaper daemon (renamed `awww` upstream; use whichever your distro ships)
- [grim](https://sr.ht/~emersion/grim/) + [slurp](https://github.com/emersion/slurp) — screenshots
- [wpctl](https://github.com/PipeWire/wireplumber) — audio control
- [brightnessctl](https://github.com/Hummer12007/brightnessctl) — backlight control
- [playerctl](https://github.com/altdesktop/playerctl) — MPRIS media control
- A [Nerd Font](https://www.nerdfonts.com/) (e.g. FiraCode Nerd Font)

## Install

Clone into `~/.config`:

```bash
git clone git@github.com:Lordsofzzzz/HyprDot.git ~/.config
```

## Workflow

```bash
# Edit configs directly
vim ~/.config/quickshell/Launcher.qml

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
├── Bar.qml                # per-screen panel window (anchored top bar)
├── Colors.qml             # generated color singleton
├── Config.qml             # hardcoded singleton (spacing, fonts, maxNotifications)
├── Launcher.qml           # app launcher overlay (SUPER+D)
├── PowerMenu.qml          # power overlay — lock/suspend/hibernate/reboot/shutdown (SUPER+L)
├── Wifi.qml               # WiFi manager overlay (SUPER+W)
├── CalendarPopup.qml      # month grid calendar overlay (ALT+C)
├── services/
│   └── BrightnessService.qml  # brightness singleton — udev monitor
└── components/
    ├── Workspaces.qml     # workspace indicators — dynamic visibility
    ├── WindowTitle.qml    # active Hyprland window title
    ├── ClockWidget.qml    # date/time display — click to open calendar
    ├── AudioWidget.qml    # PipeWire volume icon + percentage
    ├── MicMuteWidget.qml  # mic mute indicator (hidden when unmuted)
    ├── BatteryWidget.qml  # UPower battery with charge thresholds
    ├── BacklightWidget.qml# brightnessctl read/write + udev monitor (scroll to adjust)
    ├── BluetoothWidget.qml# adapter state icon (on/connected/off)
    ├── NetworkWidget.qml  # Wi-Fi / ethernet status icon
    ├── Osd.qml            # on-screen display for volume, mic, brightness
    └── NotificationPopup.qml # notification manager with DND (per-screen)
```

Color values are exposed via a generated singleton `Colors.qml`. The OSD is triggered automatically via Pipewire (`VolumeChanged`, `MutedChanged`) for volume/mute/mic, and via `BrightnessService.changed` (udev monitor) for brightness.

**`PowerMenu.qml`** — full-screen overlay with lock, suspend, hibernate, reboot, shutdown, logout. Two-step confirmation for destructive actions. Keyboard-driven (arrows, Enter, Escape).


### `alacritty/`

Terminal config. Colors (background, foreground, cursor, ANSI) come from the generated `colors.toml`.

### `templates/`

`scripts/theme-apply` renders these templates (colors from `themes/<name>/colors.toml`):

| Template | Generates |
|---|---|
| `templates/quickshell.qml` | `~/.config/quickshell/Colors.qml` |
| `templates/alacritty.toml` | `~/.config/alacritty/colors.toml` |
| `templates/hyprland-colors.lua` | `~/.config/hypr/hyprland-colors.lua` |
| `templates/gtk-colors.css` | `~/.config/gtk-3.0/colors.css` + `~/.config/gtk-4.0/colors.css` |

### `scripts/`

- `scripts/theme-apply` — `theme-apply <wallpaper> <palette>`, `restore`, `palettes`. Sets wallpaper via swww, renders templates, reloads Hyprland.
- Palettes: `~/.config/themes/<name>/colors.toml`. Drop a community theme folder in there and it shows up in the picker.
- Wallpapers: `~/Pictures/Wallpapers` (override with `HYPRDOT_WALLPAPERS`).

### `gtk-3.0/`

Contains `gtk.css` that imports the generated `colors.css`. The `colors.css` file defines libadwaita/GTK named colors — accent, window, headerbar, popover, view, and card surfaces.

> GTK4 configuration is generated locally.

### `uwsm/`

Systemd user session environment variables sourced by `uwsm`:
- NVIDIA driver vars (`LIBVA_DRIVER_NAME=nvidia`, `__GLX_VENDOR_LIBRARY_NAME=nvidia`, `GBM_BACKEND=nvidia-drm`)
- Qt platform theme (`QT_QPA_PLATFORMTHEME=gtk3`)
- Cursor sizes (`XCURSOR_SIZE=24`, `HYPRCURSOR_SIZE=24`)

---

Keep the existing generated color files until `theme-apply` is available. Quickshell requires `Colors.qml` to start.

## Keybinds

SUPER is the Windows/Mod4 key.

| Key | Action |
|---|---|
| `SUPER+Return` | Open Alacritty |
| `SUPER+Q` | Close focused window |
| `SUPER+D` | Toggle launcher |
| `SUPER+F` | Toggle fullscreen |
| `SUPER+E` | Open Nautilus |
| `SUPER+SHIFT+Q` | Logout |
| `SUPER+W` | Toggle WiFi panel |
| `SUPER+L` | Toggle power menu |
| `SUPER+T` | Wallpaper + palette picker (↑↓ row, ←→ scroll, ↵ apply) |
| `ALT+C` | Toggle calendar popup |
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

