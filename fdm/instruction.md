# Restoring FDM Omarchy theming after a fresh install

This backup contains two working routes. The package route is recommended
because it is pacman-tracked and does not depend on your username in desktop
files. The home-only route is the original setup and needs no extra package.

Both routes assume Free Download Manager is installed first:

```sh
yay -S --needed freedownloadmanager
```

Mount the backup disk first if `/mnt/media` is not present (adjust the device):

```sh
sudo mount /dev/sda3 /mnt/media
```

The backup root is `/mnt/media/Dots/fdm`.

## Route A — addon package (recommended)

Install the local package:

```sh
sudo pacman -U /mnt/media/Dots/fdm/.local/share/fdm-theme/package/freedownloadmanager-omarchy-theme-1.0.0-1-any.pkg.tar.zst
```

Create the home symlinks. These keep the old Omarchy hooks and any restored
desktop/autostart files working:

```sh
mkdir -p ~/.local/bin
ln -sfn /usr/local/bin/fdm ~/.local/bin/fdm
ln -sfn /usr/local/bin/fdm-theme ~/.local/bin/fdm-theme
```

Restore the Omarchy hooks:

```sh
mkdir -p ~/.config/omarchy/hooks/theme-set.d ~/.config/omarchy/hooks/post-update.d
cp /mnt/media/Dots/fdm/.config/omarchy/hooks/theme-set.d/50-fdm-theme \
  ~/.config/omarchy/hooks/theme-set.d/
cp /mnt/media/Dots/fdm/.config/omarchy/hooks/post-update.d/50-fdm-theme \
  ~/.config/omarchy/hooks/post-update.d/
chmod 755 ~/.config/omarchy/hooks/theme-set.d/50-fdm-theme \
  ~/.config/omarchy/hooks/post-update.d/50-fdm-theme
```

The package already installs the desktop entries in
`/usr/local/share/applications` and the fontconfig alias in
`/etc/fonts/conf.d`. No home desktop or fontconfig files are needed.

Optional autostart on login (hidden):

```sh
mkdir -p ~/.config/autostart
cat > ~/.config/autostart/FDM.desktop <<'EOF'
[Desktop Entry]
Comment=Free Download Manager
Exec=/usr/local/bin/fdm --hidden
Hidden=false
Name=FDM
NoDisplay=false
Type=Application
X-GNOME-Autostart-enabled=true
EOF
```

Register the `fdm://` handler:

```sh
xdg-mime default freedownloadmanager_fdm_up.desktop x-scheme-handler/fdm
```

## Route B — home-only (original setup)

Restore the scripts, hook scripts and fontconfig file:

```sh
mkdir -p ~/.local/bin \
  ~/.config/omarchy/hooks/theme-set.d \
  ~/.config/omarchy/hooks/post-update.d \
  ~/.config/fontconfig/conf.d
cp -a /mnt/media/Dots/fdm/.local/bin/fdm /mnt/media/Dots/fdm/.local/bin/fdm-theme ~/.local/bin/
cp -a /mnt/media/Dots/fdm/.config/omarchy/hooks/theme-set.d/50-fdm-theme \
  ~/.config/omarchy/hooks/theme-set.d/
cp -a /mnt/media/Dots/fdm/.config/omarchy/hooks/post-update.d/50-fdm-theme \
  ~/.config/omarchy/hooks/post-update.d/
cp -a /mnt/media/Dots/fdm/.config/fontconfig/conf.d/60-fdm-font.conf \
  ~/.config/fontconfig/conf.d/
chmod 755 ~/.local/bin/fdm ~/.local/bin/fdm-theme \
  ~/.config/omarchy/hooks/theme-set.d/50-fdm-theme \
  ~/.config/omarchy/hooks/post-update.d/50-fdm-theme
fc-cache -f
```

Restore the desktop entries and autostart. The backup uses `/home/linuxer` in
absolute paths, so rewrite it to your home directory:

```sh
mkdir -p ~/.local/share/applications ~/.config/autostart
for f in freedownloadmanager.desktop freedownloadmanager_fdm_up.desktop; do
  sed "s|/home/linuxer|$HOME|g" \
    "/mnt/media/Dots/fdm/.local/share/applications/$f" \
    > "$HOME/.local/share/applications/$f"
done
sed "s|/home/linuxer|$HOME|g" \
  /mnt/media/Dots/fdm/.config/autostart/FDM.desktop \
  > "$HOME/.config/autostart/FDM.desktop"
```

Do not restore `Theme_V2.qmlc.orig`; it belongs to FDM 6.37. The script will
create a fresh pristine backup for whatever FDM version is installed.

## First launch (both routes)

FDM reads the theme only at startup, and the QML cache does not exist yet after
a fresh install. The first launch creates a stock cache; the second launch is
themed.

1. Launch FDM once (the wrapper is fine), then quit it.
2. Run the theme script once:
   ```sh
   fdm-theme --print
   fdm-theme --verbose
   ```
3. Launch FDM again. The wrapper applies the palette before startup.

If the script says `no Theme_V2 cache yet`, quit FDM, rerun the script, and
launch again.

## Verify

```sh
fdm-theme --print
fc-match "IBM Plex Sans"       # should return Noto Sans
pacman -Q freedownloadmanager-omarchy-theme   # Route A only
```

## Updates and troubleshooting

- Update FDM normally with pacman/yay. The wrapper re-applies the theme on the
  next start.
- After an FDM version update, the first start may be stock while the cache
  rebuilds; the second start is themed.
- If `fdm-theme` reports `expected one ... found 0`, FDM changed its hardcoded
  QML palette. The color mapping in `fdm-theme` needs updating for that
  version. Run `fdm-theme --verbose` and inspect the new cache.
- Only dark Omarchy themes are mapped. Light themes restore FDM's stock dark
  theme.
- The addon package is local, so yay will not update it. That is fine; it only
  contains the wrapper and theme script.

## Rollback

Route A:

```sh
sudo pacman -R freedownloadmanager-omarchy-theme
rm -f ~/.local/bin/fdm ~/.local/bin/fdm-theme
cp /mnt/media/Dots/fdm/.local/bin/fdm /mnt/media/Dots/fdm/.local/bin/fdm-theme ~/.local/bin/
chmod 755 ~/.local/bin/fdm ~/.local/bin/fdm-theme
```

Route B: remove the files restored from the backup; the official
`freedownloadmanager` package is untouched.
