# Making a palette

1. Copy one: `cp -r themes/cyan themes/mynew`
2. Edit `themes/mynew/colors.toml`.
3. Apply it: press SUPER+T and pick it, or run `scripts/theme-apply <wallpaper> mynew`.
4. To keep it in git, add `!/themes/mynew/` to `.gitignore`.

## Rules

- Each line is `role = "#rrggbb"`. Use exactly 6 hex digits, no alpha.
- All 23 roles are required. A missing one stops `theme-apply`.
- Folder name: letters, digits, `_`, `.`, `-` only.
- Optional: `hyprland_active_border` and `hyprland_inactive_border` for window borders. Keep their colours close to `accent` and `selection_background`.

## What each role does

| Role | Where it shows |
|---|---|
| `background` | Bar, panels, terminal background |
| `dark_background` | GTK window and headerbar |
| `lighter_background` | GTK secondary sidebar |
| `foreground` | Main text and icons |
| `dark_foreground` | Secondary text |
| `bright_foreground` | Terminal cursor, bright white |
| `muted` | Terminal bright black (comments) |
| `accent` | Highlights, active items, buttons |
| `selection` | GTK cards |
| `selection_background` / `selection_foreground` | Terminal selection |
| `red` | Urgent notifications, errors, wrong password |
| `yellow` | Terminal search matches, caps-lock warning |
| `green`, `blue`, `magenta`, `cyan` | Terminal colours |
| `bright_*` | Brighter version of each terminal colour |

## Tips

- Keep order: `dark_background` darker than `background`, darker than `lighter_background`.
- Text colours and `accent` should be easy to read on `background`.
- Keep `red` clearly red. The shell uses it for urgent items.
- After applying, open a terminal and check the colours look right.
