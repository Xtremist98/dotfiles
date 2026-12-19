# mpv config

Backup of `~/.config/mpv` (uosc + custom glass bar, Espressuccin palette,
yellow subtitles, opensubs).

## Restore

    cp -a /mnt/media/Dots/mpv-custom/. ~/.config/mpv/

## Updating uosc

uosc carries two small local patches (compact menu size cap and cursor
autohide on file load). Manage them with:

    ~/.config/mpv/uosc-local/manage.sh status
    ~/.config/mpv/uosc-local/manage.sh patch
    ~/.config/mpv/uosc-local/manage.sh update

See `uosc-local/README.md` for details.

## Older configuration

An older backup is kept in `/mnt/media/Dots/mpv/`.
