#!/usr/bin/env bash
# Throne post-install / post-update setup for Omarchy / Arch.
# Reapplies every fix needed for TUN mode, Auto Redirect and DNS.
# Run with sudo, with Throne completely closed.
set -euo pipefail

CORE=/opt/Throne/ThroneCore
HOOK=/etc/pacman.d/hooks/throne-setcap.hook
MODULES=/etc/modules-load.d/iptables.conf
POLKIT=/etc/polkit-1/rules.d/50-throne-default-route.rules
CAPS=cap_net_admin,cap_net_raw,cap_net_bind_service,cap_sys_ptrace,cap_dac_read_search

log() { printf '%s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Run with sudo: sudo $0"

[[ -x "$CORE" ]] || die "ThroneCore not found at $CORE. Install throne-bin first (yay -S throne-bin)."

if pgrep -x Throne >/dev/null 2>&1 || pgrep -x ThroneCore >/dev/null 2>&1; then
    die "Throne is running. Quit it completely, then run this script again."
fi

log "==> Setting all five capabilities on ThroneCore"
setcap "${CAPS}+ep" "$CORE"
getcap "$CORE"

log "==> Installing pacman hook to restore capabilities on throne-bin upgrades"
mkdir -p "$(dirname "$HOOK")"
cat > "$HOOK" <<EOF
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = throne-bin

[Action]
Description = Restoring network capabilities for ThroneCore...
When = PostTransaction
Exec = /usr/bin/setcap ${CAPS}+ep ${CORE}
EOF

log "==> Loading iptables NAT modules now and at boot"
mkdir -p "$(dirname "$MODULES")"
printf 'ip_tables\niptable_nat\n' > "$MODULES"
modprobe ip_tables
modprobe iptable_nat
lsmod | grep -E '^(ip_tables|iptable_nat)' || true

log "==> Installing polkit rules for TUN DNS/route changes"
mkdir -p "$(dirname "$POLKIT")"
cat > "$POLKIT" <<'EOF'
polkit.addRule(function(action, subject) {
    var id = action.id;
    if ((subject.active || subject.user == "root") &&
        (id.indexOf("org.freedesktop.network1.") === 0 ||
         id.indexOf("org.freedesktop.resolve1.") === 0 ||
         id == "org.freedesktop.NetworkManager.settings.modify.global-dns")) {
        return polkit.Result.YES;
    }
});
EOF

log "==> Configuring Throne settings"
USER_HOME=$(getent passwd "${SUDO_USER:-$USER}" | cut -d: -f6)
DB="$USER_HOME/.config/Throne/config/throne.db"
if [[ -f "$DB" ]]; then
    cp -f "$DB" "$DB.bak.$(date +%s)"
    python3 - "$DB" <<'PY'
import json
import sqlite3
import sys

path = sys.argv[1]
con = sqlite3.connect(path)
settings = {
    "vpn_auto_redirect": "true",
    "enable_tun_routing": "false",
    "system_proxy_enabled": "false",
    "tun_mode_enabled": "true",
    "remember_enable": "true",
    "disable_privilege_req": "true",
    "kill_switch": "false",
}
for key, value in settings.items():
    con.execute("INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)", (key, value))

row = con.execute("SELECT value FROM settings WHERE key='vpn_private_ranges'").fetchone()
try:
    ranges = json.loads(row[0]) if row else []
except (TypeError, ValueError):
    ranges = []
if not isinstance(ranges, list):
    ranges = []
if "1.1.1.1/32" not in ranges:
    ranges.append("1.1.1.1/32")
con.execute(
    "INSERT OR REPLACE INTO settings(key, value) VALUES('vpn_private_ranges', ?)",
    (json.dumps(ranges, separators=(",", ":")),),
)
con.commit()
con.close()
PY
    log "    settings updated; backup saved as $DB.bak.<timestamp>"
else
    log "    WARNING: $DB not found. Launch Throne once, then rerun this script."
fi

log "==> Done. Start Throne normally (never with sudo)."
log "    Check: ip route get 1.1.1.1   (must show wlo1, not throne-tun)"
log "    Check: getcap $CORE           (all five capabilities)"
