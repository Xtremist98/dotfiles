# Ladybird H.264 proxy — dotfiles backup

Every file below is kept at the same relative path it has on the live system.
`local/` = `$HOME/.local`, `etc/` = `/etc`.

| Backup path | Restores to |
|---|---|
| `local/bin/ladybird-h264` | `~/.local/bin/ladybird-h264` |
| `local/share/applications/ladybird-h264.desktop` | `~/.local/share/applications/ladybird-h264.desktop` |
| `local/share/applications/org.ladybird.Ladybird.desktop` | `~/.local/share/applications/org.ladybird.Ladybird.desktop` (overrides the stock entry so every launch uses the wrapper) |
| `local/share/ladybird-h264/` | `~/.local/share/ladybird-h264/` |
| `etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt` | `/etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt` |

`mitmdump.log` and `mitmdump.pid` are runtime artifacts — safe to skip on restore.

## Restore

```bash
# package dependency (Arch / Omarchy)
omarchy pkg add mitmproxy

# user files
cp -a local/bin/ladybird-h264 ~/.local/bin/
cp -a local/share/applications/ladybird-h264.desktop ~/.local/share/applications/
cp -a local/share/applications/org.ladybird.Ladybird.desktop ~/.local/share/applications/
cp -a local/share/ladybird-h264 ~/.local/share/
chmod +x ~/.local/bin/ladybird-h264
update-desktop-database ~/.local/share/applications 2>/dev/null || true

# system CA anchor (needs root)
sudo install -m 0644 \
  etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt \
  /etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt
sudo update-ca-trust extract
```

Then launch `~/.local/bin/ladybird-h264` or the "Ladybird (H.264 / YouTube)"
app entry. Details and removal steps are in
`local/share/ladybird-h264/README.md`.
