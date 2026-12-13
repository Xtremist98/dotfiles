#!/usr/bin/env bash
# Install the watcher that reapplies the patches after a hikari update, then
# apply them once. Run this after restoring this mpv config on a new machine.
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
unitdir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

mkdir -p "$unitdir"
install -m 644 "$here/systemd/hikari-custom-patches.service" "$unitdir/"
install -m 644 "$here/systemd/hikari-custom-patches.path" "$unitdir/"

systemctl --user daemon-reload
systemctl --user enable --now hikari-custom-patches.service
systemctl --user enable --now hikari-custom-patches.path

"$here/apply.sh"

echo "hikari-custom: patches applied; update watcher enabled."
