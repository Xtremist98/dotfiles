#!/usr/bin/env bash
# Reapply every zram/swap/memory/audio-mlock fix. Idempotent; works on a
# fresh Omarchy install. Usage:  sudo bash install.sh
set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/files"
MARKER=/var/lib/zram-swap-last-install

TARGET_USER="${SUDO_USER:-${TARGET_USER:-$(id -un)}}"
TARGET_UID="$(id -u "$TARGET_USER")"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
[[ -n "$TARGET_HOME" && -d "$TARGET_HOME" ]] || TARGET_HOME="/home/$TARGET_USER"
SWAP_SIZE="${SWAP_SIZE:-4G}"
SWAP_FILE="${SWAP_FILE:-/swap/swapfile}"

if [[ $EUID -ne 0 ]]; then
  exec sudo env "SWAP_SIZE=$SWAP_SIZE" "SWAP_FILE=$SWAP_FILE" "TARGET_USER=$TARGET_USER" bash "$0" "$@"
fi

echo "Target user: $TARGET_USER (uid $TARGET_UID), home $TARGET_HOME, swap $SWAP_FILE ($SWAP_SIZE)"

echo "== 1/9: retire old swappiness overrides; keep Omarchy's low-RAM value of 100 =="
for old in /etc/sysctl.d/100-audio-tuning.conf \
           /etc/sysctl.d/zz-audio-tuning.conf \
           /etc/sysctl.d/zzz-audio-tuning.conf; do
  if [[ -f "$old" ]]; then
    mv "$old" "$old.bak"
    echo "  retired $old -> .bak"
  fi
done
# No replacement: Omarchy's /etc/sysctl.d/zz-omarchy-low-memory.conf sets
# vm.swappiness=100 on machines <=16 GiB. Audio buffers are mlocked and zram
# uses lzo-rle, so the old reason for pinning 60 no longer applies.

echo "== 2/9: zram compression override (lzo-rle) =="
install -Dm644 "$SRC/etc/systemd/zram-generator.conf.d/99-audio-lzo.conf" \
  /etc/systemd/zram-generator.conf.d/99-audio-lzo.conf
if [[ -r /sys/block/zram0/comp_algorithm ]]; then
  cur="$(sed -n 's/.*\[\([^]]*\)\].*/\1/p' /sys/block/zram0/comp_algorithm 2>/dev/null || true)"
  if [[ -n "$cur" && "$cur" != lzo-rle ]]; then
    echo "  current algorithm is '$cur'; recreating zram0"
    swapoff /dev/zram0 2>/dev/null || true
    echo 1 > /sys/block/zram0/reset 2>/dev/null || zramctl -r /dev/zram0 2>/dev/null || true
    systemctl daemon-reload
    systemctl restart systemd-zram-setup@zram0.service
    sleep 2
  else
    echo "  already lzo-rle (or no zram device); no device rebuild needed"
  fi
fi

echo "== 3/9: oomd thresholds + MemoryLow drop-ins =="
install -Dm644 "$SRC/etc/systemd/oomd.conf.d/zz-user.conf" /etc/systemd/oomd.conf.d/zz-user.conf
install -Dm644 "$SRC/etc/systemd/system/user.slice.d/zz-user-memory.conf"    /etc/systemd/system/user.slice.d/zz-user-memory.conf
install -Dm644 "$SRC/etc/systemd/system/user-.slice.d/zz-user-memory.conf"   /etc/systemd/system/user-.slice.d/zz-user-memory.conf
install -Dm644 "$SRC/etc/systemd/system/user@.service.d/zz-user-memory.conf"  /etc/systemd/system/user@.service.d/zz-user-memory.conf
install -Dm644 "$SRC/etc/systemd/system/user@.service.d/zz-user-memlock.conf" /etc/systemd/system/user@.service.d/zz-user-memlock.conf

echo "== 4/9: memlock configs (root + user) =="
sed "s/__USER__/$TARGET_USER/g" "$SRC/etc/security/limits.d/99-audio-memlock.conf.tpl" \
  > /etc/security/limits.d/99-audio-memlock.conf
chmod 644 /etc/security/limits.d/99-audio-memlock.conf
GRP="$(id -gn "$TARGET_USER")"
for unit in pipewire.service pipewire-pulse.service; do
  install -Dm644 -o "$TARGET_USER" -g "$GRP" \
    "$SRC/user/.config/systemd/user/$unit.d/limits.conf" \
    "$TARGET_HOME/.config/systemd/user/$unit.d/limits.conf"
done
install -Dm644 -o "$TARGET_USER" -g "$GRP" \
  "$SRC/user/.config/pipewire/pipewire.conf.d/99-realtime-mlock.conf" \
  "$TARGET_HOME/.config/pipewire/pipewire.conf.d/99-realtime-mlock.conf"
# install -D creates missing parent dirs as root; make them user-writable
chown -R "$TARGET_USER:$GRP" \
  "$TARGET_HOME/.config/systemd/user/pipewire.service.d" \
  "$TARGET_HOME/.config/systemd/user/pipewire-pulse.service.d" \
  "$TARGET_HOME/.config/pipewire/pipewire.conf.d" 2>/dev/null || true

echo "== 5/9: disk swapfile (no hibernation) =="
SWAP_FILE="$SWAP_FILE" SWAP_SIZE="$SWAP_SIZE" bash "$HERE/swapfile.sh"

echo "== 6/9: apply sysctl + systemd, live properties =="
sysctl --system >/dev/null
systemctl daemon-reload
systemctl restart systemd-oomd
# Match Omarchy's newer hard MemoryMin=1G down to 256M, live as well as on disk
systemctl set-property --runtime user.slice               MemoryMin=256M MemoryLow=256M || true
systemctl set-property --runtime "user-$TARGET_UID.slice"  MemoryMin=256M MemoryLow=256M || true
systemctl set-property --runtime "user@$TARGET_UID.service" MemoryMin=256M MemoryLow=256M || true

echo "== 7/9: raise the running user manager's memlock =="
MGR="$(pgrep -u "$TARGET_UID" -x systemd | head -1 || true)"
if [[ -n "$MGR" ]]; then
  prlimit --pid "$MGR" --memlock=unlimited:unlimited
else
  echo "  no running user manager; this applies at next login"
fi

echo "== 8/9: restart audio so mlock-all takes effect =="
if ! runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR="/run/user/$TARGET_UID" \
     systemctl --user restart pipewire pipewire-pulse 2>/dev/null; then
  echo "  could not restart audio from here; log out/in to pick up memlock"
fi

date '+%Y-%m-%d %H:%M:%S' > "$MARKER"
echo "== 9/9: verification =="
bash "$HERE/verify.sh"
echo
echo "Done. Everything persists across reboots via /etc/fstab and the drop-ins."
