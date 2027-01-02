# mpv config

Backup of `~/.config/mpv` (uosc + custom glass bar, Omarchy theme palette,
yellow subtitles, opensubs).

## Restore

    cp -a /mnt/media/Dots/mpv/. ~/.config/mpv/

Also restore the theme-switch hook so mpv keeps following Omarchy themes:

    mkdir -p ~/.config/omarchy/hooks/theme-set.d
    cp -a /mnt/media/Dots/omarchy/hooks/theme-set.d/60-mpv-theme ~/.config/omarchy/hooks/theme-set.d/

## Theme colors

`mpv.conf` includes the generated `theme.conf` (`include=~~/theme.conf`).
`theme-sync.sh` writes that file from the active Omarchy theme's `colors.toml`
using `omarchy-theme-color`:

- `accent` → uosc/glass-bar foreground, window border, OSD text
- `background` → surfaces, OSD outline, foreground text
- `foreground` → menu/bar text
- `green` / `red` / `blue` / `orange` → success / error / match / heatmap
- `curtain` → the background darkened by 40%

Yellow subtitles stay fixed (not theme-driven). The `theme-set` hook at
`~/.config/omarchy/hooks/theme-set.d/60-mpv-theme` runs `theme-sync.sh` after
every Omarchy theme change. Restart mpv to pick up a new theme; to regenerate
manually:

    ~/.config/mpv/theme-sync.sh

## Updating uosc

uosc carries two small local patches (compact menu size cap and cursor
autohide on file load). Manage them with:

    ~/.config/mpv/uosc-local/manage.sh status
    ~/.config/mpv/uosc-local/manage.sh patch
    ~/.config/mpv/uosc-local/manage.sh update

See `uosc-local/README.md` for details.
