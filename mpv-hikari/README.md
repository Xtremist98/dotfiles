# mpv — hikari mode

Backup of `~/.config/mpv` with hikari 0.14.0 and the personal customisations.

Custom snad-style bar (no blur): `scripts/hikari-glass-bar.lua` replaces uosc's
visible timeline/controls with a translucent panel, an Android-style wavy seek
bar with knob, a big play/pause circle and a row of clickable icons below the
seek bar (prev, ±10 s, next, mute, settings, loop, playlist, fullscreen, time).
uosc menus and all hikari scripts remain available (hikari keys Alt+S etc.).
`script-opts/hikari_glass_bar.conf` holds opacity and hover distance.

Other settings: Espressuccin palette, Noto Sans OSD font, default directory
`/mnt/media/Music-Video`, volume settings, menu_item_height=30, font_scale=1.2,
`extra_openings=opening%s+credits` for GoT's "Opening Credits", and
`hikari-resume.conf ask=no` for automatic resume.
`hikari-skip.conf margin_bottom=145` clears the custom bar.

Local patch: `scripts/uosc/lib/cursor.lua` re-arms cursor autohide after each
`file-loaded` so the bar fades again after hikari's next-episode button.
A hikari update overwrites it — reapply from this backup.

`input.conf` also has Ctrl+RIGHT / Ctrl+LEFT seek 85 s.

## Restore

    cp -a /mnt/media/Dots/mpv-hikari/. ~/.config/mpv/

## Pre-hikari mode

The previous (pre-hikari) configuration is kept in `/mnt/media/Dots/mpv/`.

Switch back with:

    cp -a /mnt/media/Dots/mpv/. ~/.config/mpv/
