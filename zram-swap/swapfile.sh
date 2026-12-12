#!/usr/bin/env bash
# Create a plain disk swapfile at pri=0. No hibernation, no resume parameters,
# no mkinitcpio/boot rebuild, no reboot. Safe to re-run.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  exec sudo env "SWAP_FILE=${SWAP_FILE:-/swap/swapfile}" "SWAP_SIZE=${SWAP_SIZE:-4G}" bash "$0" "$@"
fi

SWAP_FILE="${SWAP_FILE:-/swap/swapfile}"
SWAP_DIR="$(dirname "$SWAP_FILE")"
SWAP_SIZE="${SWAP_SIZE:-4G}"

if swapon --show=NAME | grep -Fxq "$SWAP_FILE"; then
  echo "$SWAP_FILE is already active. Nothing to do."
  exit 0
fi

echo "== 1/5: prepare location =="
mkdir -p "$SWAP_DIR"
FSTYPE="$(findmnt -no FSTYPE -T "$SWAP_DIR" 2>/dev/null || true)"
if [[ "$FSTYPE" == btrfs ]]; then
  if btrfs subvolume show "$SWAP_DIR" >/dev/null 2>&1; then
    echo "  $SWAP_DIR is already a btrfs subvolume"
  else
    btrfs subvolume create "$SWAP_DIR" 2>/dev/null || echo "  using a plain directory"
  fi
  chattr +C "$SWAP_DIR"
fi

echo "== 2/5: create ${SWAP_SIZE} nocow swapfile =="
if [[ ! -f "$SWAP_FILE" ]]; then
  if [[ "$FSTYPE" == btrfs ]] && command -v btrfs >/dev/null 2>&1; then
    btrfs filesystem mkswapfile --size "$SWAP_SIZE" "$SWAP_FILE"
  else
    fallocate -l "$SWAP_SIZE" "$SWAP_FILE"
    chmod 600 "$SWAP_FILE"
    mkswap "$SWAP_FILE"
  fi
else
  echo "  file already exists; reusing"
fi

echo "== 3/5: fstab entry at pri=0 (only once) =="
if ! grep -Fq "$SWAP_FILE" /etc/fstab; then
  cp -a /etc/fstab "/etc/fstab.$(date +%Y%m%d%H%M%S).back"
  printf '\n# Disk swap overflow for zram (no hibernation)\n%s none swap defaults,pri=0 0 0\n' "$SWAP_FILE" >> /etc/fstab
  echo "  added"
else
  echo "  already present"
fi

echo "== 4/5: enable swap =="
swapon -p 0 "$SWAP_FILE" || true

echo "== 5/5: result =="
swapon --show
echo
echo "Done. No reboot required."
