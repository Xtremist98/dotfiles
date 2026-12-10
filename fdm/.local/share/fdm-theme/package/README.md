# Free Download Manager — Omarchy theme integration

This package adds the current Omarchy palette to Free Download Manager (FDM)
without modifying `/opt` or the official package. It ships:

- `/usr/local/bin/fdm` — launcher wrapper that applies the palette first
- `/usr/local/bin/fdm-theme` — palette patcher
- desktop entries in `/usr/local/share/applications` (override the originals)
- `/etc/fonts/conf.d/60-fdm-font.conf` — maps FDM's hardcoded `IBM Plex Sans`
  to `Noto Sans`

FDM's UI is compiled QML with a hardcoded palette. The script rewrites the
compiled theme cache under `~/.cache/Softdeluxe/Free Download Manager/qmlcache`;
it never touches `/opt/freedownloadmanager`. FDM reads the cache at startup, so
a restart is required after a theme change.

## Install

```sh
sudo pacman -U freedownloadmanager-omarchy-theme-1.0.0-1-any.pkg.tar.zst
```

## One-time migration from the home-directory setup

If you previously used `~/.local/bin/fdm` and `~/.local/bin/fdm-theme`, point
them at the packaged versions so existing Omarchy hooks, desktop entries and
autostart files keep working:

```sh
ln -sfn /usr/local/bin/fdm ~/.local/bin/fdm
ln -sfn /usr/local/bin/fdm-theme ~/.local/bin/fdm-theme
```

Optional cleanup (the package installs system-wide equivalents):

```sh
rm -f ~/.config/fontconfig/conf.d/60-fdm-font.conf
fc-cache -f
```

Keep `~/.local/share/fdm-theme/Theme_V2.qmlc.orig`; it is the pristine cache
backup used by `fdm-theme`.

## Updates

Update FDM normally with pacman/yay. The wrapper re-applies the theme on the
next start. After an FDM update, the first start can show the stock theme while
FDM rebuilds its QML cache; the second start is themed. If `fdm-theme` reports
a mismatch, the QML color mapping needs updating for that version.

## Commands

```sh
fdm-theme --print     # show the colors that would be applied
fdm-theme --restore   # restore FDM's stock dark theme
fdm-theme --verbose   # explain what happened
```

## Notes

- Only Omarchy dark themes are mapped; light themes restore FDM's stock dark
  theme.
- FDM is Freeware, not open source. This package contains only the theme
  integration scripts; it does not redistribute FDM.
- The scripts are MIT licensed.
