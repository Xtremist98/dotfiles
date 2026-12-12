#!/usr/bin/env bash
# Reapply the Ladybird H.264 proxy setup on a fresh Omarchy install.
# Run from anywhere after /mnt/media is mounted.
set -euo pipefail

SRC="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v mitmdump >/dev/null 2>&1; then
    echo "mitmproxy is missing. Install it first: omarchy pkg add mitmproxy" >&2
    exit 1
fi

echo "Restoring Ladybird H.264 setup from $SRC"

mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications" "$HOME/.local/share/ladybird-h264"
install -m 0755 "$SRC/local/bin/ladybird-h264" "$HOME/.local/bin/ladybird-h264"
install -m 0644 "$SRC/local/share/applications/ladybird-h264.desktop" \
    "$HOME/.local/share/applications/ladybird-h264.desktop"
# Override the stock Ladybird entry too, so every launch path uses the wrapper.
install -m 0644 "$SRC/local/share/applications/org.ladybird.Ladybird.desktop" \
    "$HOME/.local/share/applications/org.ladybird.Ladybird.desktop"
cp -a "$SRC/local/share/ladybird-h264/." "$HOME/.local/share/ladybird-h264/"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
fi

sudo install -m 0644 \
    "$SRC/etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt" \
    /etc/ca-certificates/trust-source/anchors/ladybird-h264-mitmproxy.crt
sudo update-ca-trust extract

echo
echo "Done. Launch with: ~/.local/bin/ladybird-h264"
echo "Or open \"Ladybird (H.264 / YouTube)\" from the app launcher."
