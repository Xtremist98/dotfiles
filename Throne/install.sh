#!/usr/bin/env bash
# One-command installer: bash /mnt/media/Dots/Throne/install.sh
# Re-execs itself with sudo, then runs the full Throne setup.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

exec /mnt/media/Dots/Throne/throne-setup.sh
