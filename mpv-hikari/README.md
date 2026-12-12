# mpv — hikari mode

Backup of `~/.config/mpv` with hikari 0.14.0 and the personal customisations
merged back in: Espressuccin palette, compact 9 px timeline bar shown only on
hover (no progress line), smaller controls (22) and top bar (30),
menu_item_height=30, Noto Sans OSD font, volume settings, default directory
`/mnt/media/Music-Video`, skip-button margin (55), and
`extra_openings=opening%s+credits` for GoT's "Opening Credits" chapter.

Custom style (no blur): `scripts/hikari-glass-bar.lua` + `script-opts/
hikari_glass_bar.conf` draw a translucent rounded panel and an Android-style
wavy seek bar with knob over uosc's timeline. uosc keeps all input and menus;
the overlay only draws while the pointer is near the bottom and updates at
most 10 times/second.

`hikari-resume.conf` uses `ask=no`: hikari seeks to its saved position on file
load without showing a prompt (mpv's own save-position-on-quit only works on a
clean quit, not a power-off).

Local patch: `scripts/uosc/lib/cursor.lua` re-arms cursor autohide and clears
uosc's held visibility shortly after each `file-loaded`, so the bar fades
again after hikari's next-episode button. A hikari update will overwrite this
patch — reapply from this backup.

`input.conf` also has user bindings: Ctrl+RIGHT / Ctrl+LEFT seek 85 s.

## Restore

    cp -a /mnt/media/Dots/mpv-hikari/. ~/.config/mpv/

## Pre-hikari mode

The previous (pre-hikari) configuration is kept in `/mnt/media/Dots/mpv/`.

Switch back with:

    cp -a /mnt/media/Dots/mpv/. ~/.config/mpv/
