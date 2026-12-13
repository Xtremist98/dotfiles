#!/usr/bin/env bash
# Undo everything install.sh did. Usage:  sudo bash uninstall.sh
set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
MARKER=/var/lib/zram-swap-last-install
SWAP_FILE="${SWAP_FILE:-/swap/swapfile}"
SWAP_DIR="$(dirname "$SWAP_FILE")"
TARGET_USER="${SUDO_USER:-$(id -un)}"
TARGET_UID="$(id -u "$TARGET_USER")"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
[[ -n "$TARGET_HOME" && -d "$TARGET_HOME" ]] || TARGET_HOME="/home/$TARGET_USER"

if [[ $EUID -ne 0 ]]; then exec sudo env "SWAP_FILE=$SWAP_FILE" bash "$0" "$@"; fi

echo "This removes the swapfile and all memory/audio-mlock drop-ins. Continue? [y/N]"
read -r answer
[[ "$answer" == y || "$answer" == Y ]] || { echo "aborted"; exit 0; }

echo "== removing fstab entry =="
if grep -Fq "$SWAP_FILE" /etc/fstab; then
  cp -a /etc/fstab "/etc/fstab.$(date +%Y%m%d%H%M%S).uninstall-back"
  grep -Fv "$SWAP_FILE" /etc/fstab > "/tmp/fstab.zswap.$$"
  cat "/tmp/fstab.zswap.$$" > /etc/fstab
  rm -f "/tmp/fstab.zswap.$$"
fi

echo "== disabling and deleting swapfile =="
swapoff "$SWAP_FILE" 2>/dev/null || true
rm -f "$SWAP_FILE"
if [[ -z "$(find "$SWAP_DIR" -mindepth 1 -print -quit 2>/dev/null)" ]]; then
  if btrfs subvolume show "$SWAP_DIR" >/dev/null 2>&1; then
    btrfs subvolume delete "$SWAP_DIR" || true
  else
    rmdir "$SWAP_DIR" 2>/dev/null || true
  fi
else
  echo "  $SWAP_DIR not empty; left in place"
fi

echo "== removing config files =="
rm -f /etc/sysctl.d/zz-audio-tuning.conf \
      /etc/systemd/zram-generator.conf.d/99-audio-lzo.conf \
      /etc/systemd/oomd.conf.d/zz-user.conf \
      /etc/systemd/system/user.slice.d/zz-user-memory.conf \
      /etc/systemd/system/user-.slice.d/zz-user-memory.conf \
      /etc/systemd/system/user@.service.d/zz-user-memory.conf \
      /etc/systemd/system/user@.service.d/zz-user-memlock.conf \
      /etc/security/limits.d/99-audio-memlock.conf \
      "$TARGET_HOME/.config/systemd/user/pipewire.service.d/limits.conf" \
      "$TARGET_HOME/.config/systemd/user/pipewire-pulse.service.d/limits.conf" \
      "$TARGET_HOME/.config/pipewire/pipewire.conf.d/99-realtime-mlock.conf"
if [[ -f /etc/sysctl.d/100-audio-tuning.conf.bak ]]; then
  mv /etc/sysctl.d/100-audio-tuning.conf.bak /etc/sysctl.d/100-audio-tuning.conf
fi
rm -f "$MARKER"

echo "== reloading =="
sysctl --system >/dev/null
systemctl daemon-reload
systemctl restart systemd-oomd
# Restore Omarchy's current shipped defaults (hard 1G min, no soft low)
systemctl set-property --runtime user.slice               MemoryMin=1073741824 MemoryLow=infinity || true
systemctl set-property --runtime "user-$TARGET_UID.slice"  MemoryMin=1073741824 MemoryLow=infinity || true
systemctl set-property --runtime "user@$TARGET_UID.service" MemoryMin=1073741824 MemoryLow=infinity || true

echo
echo "Done. MemoryLow/memlock revert fully at next login or reboot."
echo "Re-run $HERE/install.sh to restore everything."
