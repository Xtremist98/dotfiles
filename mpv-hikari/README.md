# mpv — hikari mode

Backup of `~/.config/mpv` with hikari 0.14.0 and the personal customisations
merged back in: Espressuccin palette, compact chapter-tinted timeline (16 px,
chapter_ranges openings sage / endings orange), smaller controls (22) and top
bar (30), menu_item_height=30, Noto Sans OSD font, volume settings, default
directory `/mnt/media/Music-Video`, skip-button margin (62), and
`extra_openings=opening%s+credits` for GoT's "Opening Credits" chapter.

`hikari-resume.conf` uses `ask=no`: hikari seeks to its saved position on file
load without showing a prompt (mpv's own save-position-on-quit only works on a
clean quit, not a power-off).

Local patch: `scripts/uosc/lib/cursor.lua` re-arms cursor autohide and clears
uosc's held visibility shortly after each `file-loaded`, so the bar fades
again after hikari's next-episode button. A hikari update will overwrite this
patch — reapply from this backup.

`input.conf` also has user bindings: Ctrl+RIGHT / Ctrl+LEFT seek 85 s.
`autosub.lua` is disabled and kept in `disabled-scripts/` (not `scripts/`).

## Restore

    cp -a /mnt/media/Dots/mpv-hikari/. ~/.config/mpv/

## Pre-hikari mode

The previous (pre-hikari) configuration is kept in `/mnt/media/Dots/mpv/`.

Switch back with:

    cp -a /mnt/media/Dots/mpv/. ~/.config/mpv/
