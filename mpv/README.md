# mpv config

Backup of `~/.config/mpv` (mpv-youtube-layout + opensubs, Omarchy theme
palette, yellow subtitles).

## Restore

    cp -a /mnt/media/Dots/mpv/. ~/.config/mpv/

Also restore the theme-switch hook so mpv keeps following Omarchy themes:

    mkdir -p ~/.config/omarchy/hooks/theme-set.d
    cp -a /mnt/media/Dots/mpv/60-mpv-theme ~/.config/omarchy/hooks/theme-set.d/

## UI (mpv-youtube-layout)

Controller: `scripts/mpv-youtube-layout.lua` from
<https://github.com/Camren584/mpv-youtube-layout> (v1.3.0), with local edits:

- Theme color options (`surfaceColor`, `textColor`, `infoColor`,
  `successColor`) wired to `theme.conf`.
- Opensubs results and status messages render in the controller menu
  (**Settings → Subtitles/CC → Search online subtitles**; **b** still works).
- Subtitle lift above the controls accounts for `sub-scale`, so styled text
  captions clear the timeline at any window size.

Only `osc=no` is required; `mpv.conf` also sets `osd-bar=no`, `border=no`,
`keep-open=yes`. The controller supplies its own keyboard and mouse bindings;
`input.conf` holds only extra custom bindings. If upgrading the controller
from upstream, re-apply the local theme and opensubs edits.

## Theme colors

`mpv.conf` includes the generated `theme.conf` (`include=~~/theme.conf`).
`theme-sync.sh` writes that file from the active Omarchy theme's `colors.toml`
using `omarchy-theme-color`:

- `accent` → seek bar and active controls (`seekbarFgColor`), OSD text
- `background` → controller surfaces (`surfaceColor`), OSD outline
- `foreground` → controller text and icons (`textColor`)
- `blue` → timestamps, chapter chips, stats (`infoColor`)
- `green` → stats graph (`successColor`)

Colors are converted to ASS `BBGGRR` byte order. Yellow subtitles stay fixed
(not theme-driven). The `theme-set` hook at
`~/.config/omarchy/hooks/theme-set.d/60-mpv-theme` runs `theme-sync.sh` after
every Omarchy theme change. Restart mpv to pick up a new theme; regenerate
manually with:

    ~/.config/mpv/theme-sync.sh

## Opensubs

`scripts/opensubs.lua` integrates with the controller menu
(**Settings → Subtitles/CC → Search online subtitles**; **b** also works).
Config lives in `script-opts/opensubs.conf`; downloads are cached in
`~/.config/mpv/subtitles` for streams/read-only paths. `auto=off` keeps
automatic downloads disabled.
