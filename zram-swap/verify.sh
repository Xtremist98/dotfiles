#!/usr/bin/env bash
# Status check. Does not need sudo.
set -uo pipefail
MARKER=/var/lib/zram-swap-last-install
UNAME="${SUDO_USER:-$(id -un)}"
UID_N="$(id -u "$UNAME")"

echo "=== SWAP (want zram0 @ pri 100 + /swap/swapfile @ pri 0) ==="
swapon --show

echo
echo "=== SWAP USAGE (must stay well under 90%) ==="
awk '/SwapTotal/{t=$2}/SwapFree/{f=$2}END{printf "total=%d MiB used=%d MiB (%.1f%%)\n",t/1024,(t-f)/1024,100*(t-f)/t}' /proc/meminfo

echo
echo "=== SWAPPINESS (want 100 = Omarchy low-RAM profile) ==="
sysctl vm.swappiness

echo
echo "=== zram ALGORITHM (want lzo-rle) ==="
cat /sys/block/zram0/comp_algorithm 2>/dev/null || echo "no zram0"

echo
echo "=== oomd EFFECTIVE (want 95% / 80% / 20s) ==="
systemd-analyze cat-config systemd/oomd.conf 2>/dev/null \
  | grep -E '^(SwapUsedLimit|DefaultMemoryPressureLimit|DefaultMemoryPressureDurationSec)=' || true

echo
echo "=== memory.min + memory.low (want 268435456 = 256M each) ==="
for c in /sys/fs/cgroup/user.slice \
         "/sys/fs/cgroup/user.slice/user-$UID_N.slice" \
         "/sys/fs/cgroup/user.slice/user-$UID_N.slice/user@$UID_N.service"; do
  printf '%s: min=' "$c"; cat "$c/memory.min" 2>/dev/null || echo -n n/a
  printf ' low='; cat "$c/memory.low" 2>/dev/null || echo n/a
done

echo
echo "=== MEMLOCK ==="
MID="$(pgrep -u "$UID_N" -x systemd | head -1 || true)"
if [[ -n "$MID" ]]; then prlimit --pid "$MID" --memlock | tail -1; else echo "no user manager"; fi

echo
echo "=== oomd KILLS ==="
if [[ -r "$MARKER" ]]; then
  SINCE="$(cat "$MARKER")"
  HITS="$(journalctl -b --since "$SINCE" --no-pager 2>/dev/null | grep -E 'systemd-oomd.*(Marked|killed)' || true)"
  if [[ -n "$HITS" ]]; then echo "$HITS" | tail -20; else echo "  none since last install ($SINCE)"; fi
else
  echo "  no install marker; showing last 10 (may be historical)"
  journalctl -b --no-pager 2>/dev/null | grep -E 'systemd-oomd.*(Marked|killed)' | tail -10 || true
fi
