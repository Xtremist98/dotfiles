# Local uosc patches

uosc is upstream code, with two small local patches kept in `patches/`:

1. `0001-menu-size-cap.patch`
   - Adds `menu_max_width` / `menu_max_height` options (default `0.42` / `0.58`)
     in `scripts/uosc/main.lua`.
   - Applies the cap to the whole menu panel in
     `scripts/uosc/elements/Menu.lua`, so long folder/playlist listings scroll
     inside a compact panel.
2. `0002-cursor-autohide-on-file-load.patch`
   - When a new file loads (`scripts/uosc/lib/cursor.lua`), re-arms cursor
     autohide and clears any forced hold left by the previous file.

Everything else in `scripts/uosc/` (and the bundled fonts) is upstream.

## Maintenance commands

Run from anywhere:

    ~/.config/mpv/uosc-local/manage.sh status
    ~/.config/mpv/uosc-local/manage.sh patch
    ~/.config/mpv/uosc-local/manage.sh update          # latest release
    ~/.config/mpv/uosc-local/manage.sh update 5.14.0  # specific version

- `update`: downloads upstream `uosc.zip`, replaces `scripts/uosc` and the
  bundled uosc fonts, keeps your `script-opts/uosc.conf`, then reapplies the
  local patches. If a patch no longer applies, the previous uosc is restored
  automatically so mpv keeps working.
- `patch`: reapplies the patches to the installed uosc. Use this after
  updating uosc from its built-in menu (`Update uosc`), which installs clean
  upstream files.
- `status`: shows the installed version and whether each patch is `applied`,
  `pending`, or in `conflict`.

## When a patch conflicts

An uosc update can change the surrounding code so a hunk no longer matches.
The script will restore the old install and report which patch failed. Port
the small edit into the new `scripts/uosc/...` file, then regenerate the patch
against clean upstream files, keeping the same header paths
(`a/scripts/uosc/...` and `b/scripts/uosc/...`) so `patch -p1` from the mpv
config directory still works.
