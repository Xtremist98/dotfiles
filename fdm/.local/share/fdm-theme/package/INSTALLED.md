# Installed FDM Omarchy theme package

- Installed: 2026-12-10 10:34 PKT
- Package: `freedownloadmanager-omarchy-theme 1.0.0-1`
- Source and built package: this directory
- Home migration:
  - `~/.local/bin/fdm` -> `/usr/local/bin/fdm`
  - `~/.local/bin/fdm-theme` -> `/usr/local/bin/fdm-theme`
- The original home scripts remain at `/mnt/media/Dots/fdm/.local/bin/`
- FDM was running during installation; the next launch uses the packaged
  wrapper. The current instance was already themed.

## Uninstall and restore the home scripts

```sh
sudo pacman -R freedownloadmanager-omarchy-theme
rm -f ~/.local/bin/fdm ~/.local/bin/fdm-theme
cp /mnt/media/Dots/fdm/.local/bin/fdm ~/.local/bin/fdm
cp /mnt/media/Dots/fdm/.local/bin/fdm-theme ~/.local/bin/fdm-theme
chmod 755 ~/.local/bin/fdm ~/.local/bin/fdm-theme
```

The home fontconfig file and Omarchy hooks are untouched, so the original
setup keeps working after restoring the scripts.
