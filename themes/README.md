# Making a palette

1. Copy one: `cp -r themes/fern themes/mynew`
2. Edit `themes/mynew/colors.toml`.
3. Apply it: press SUPER+T and pick it, or run `scripts/theme-apply <wallpaper> mynew`.
4. To keep it in git, add `!/themes/mynew/` to `.gitignore`.

## Rules

- Each line is `role = "#rrggbb"`. Use exactly 6 hex digits, no alpha.
- All 22 colour roles are required. The picker skips invalid palettes. Run `scripts/theme-apply palettes` to see why a palette was skipped.
- Folder name: letters, digits, `_`, `.`, `-` only.
- Optional: `mode = "dark"` or `"light"`. It sets GTK dark or light for apps. Default is dark.
- Optional: `icon_theme = "kora"`. It sets the GTK icon theme. If left out, the icon theme is not changed.
- Optional: `hyprland_active_border` and `hyprland_inactive_border` for window borders. Keep their colours close to `accent` and `selection_background`.

## What each role does

| Role | Where it shows |
|---|---|
| `background` | Bar, panels, terminal, GTK windows, headerbars, primary sidebars and content areas, lock screen password field |
| `lighter_background` | GTK popovers and secondary sidebars |
| `foreground` | Main text and icons, lock screen clock and password text |
| `dark_foreground` | Secondary text, lock screen date and dimmed battery indicator |
| `bright_foreground` | Terminal cursor, bright white |
| `muted` | Terminal bright black (comments) |
| `accent` | Highlights, active items, buttons, lock screen password-check indicator |
| `selection` | GTK cards |
| `selection_background` / `selection_foreground` | Terminal selection |
| `red` | Urgent notifications, errors, wrong password |
| `yellow` | Terminal search matches, caps-lock warning |
| `green`, `blue`, `magenta`, `cyan` | Terminal colours |
| `bright_*` | Brighter version of each terminal colour |

## Tips

- Keep `lighter_background` a little lighter than `background` so GTK popovers stand out.
- Text colours and `accent` should be easy to read on `background`.
- Keep `red` clearly red. The shell uses it for urgent items.
- After applying, open a terminal and check the colours look right.
