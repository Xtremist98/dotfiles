#!/usr/bin/env bash
# Reapply the local hikari/uosc customisations that a hikari update replaces.
#
# hikari replaces scripts/uosc entirely when any of its files differ from the
# recorded hashes, replaces scripts/hikari-*.lua, and rewrites
# script-opts/uosc.conf. This script puts the local patches back. It is
# idempotent: already-patched files are left alone.
#
# Run by hand after a hikari update, or automatically by the systemd units in
# systemd/ (install once with ./install.sh).

set -u

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cfg="${XDG_CONFIG_HOME:-$HOME/.config}/mpv"
log="$here/apply.log"
lock="$here/.apply.lock"

mkdir -p "$here"
exec 9>"$lock"
flock -w 20 9 || exit 0

say() { printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$log"; }

changed=0
failed=0

# apply_one <patch file> <target relative to the mpv config dir> <marker>
apply_one() {
	local patch=$1 target=$2 marker=$3
	if [ ! -f "$cfg/$target" ]; then
		say "MISSING $target"
		failed=1
		return
	fi
	if grep -qF -- "$marker" "$cfg/$target"; then
		return
	fi
	if patch -p1 -d "$cfg" --forward --batch --silent \
		<"$here/patches/$patch" >>"$log" 2>&1; then
		say "APPLIED $target"
		changed=1
	else
		say "FAILED $target ($patch) - upstream file changed; rebase the patch"
		failed=1
	fi
}

apply_one uosc-menu-max-main.patch scripts/uosc/main.lua \
	"hikari patch: menus never grow past"
apply_one uosc-menu-max-menu.patch scripts/uosc/elements/Menu.lua \
	"hikari patch: cap the panel itself"
apply_one uosc-cursor-autohide.patch scripts/uosc/lib/cursor.lua \
	"Hikari's skip/next-button overlay"
apply_one hikari-palettes-espressuccin.patch scripts/hikari-palettes.lua \
	"id = 'espressuccin'"

# The options themselves live in hikari-custom/uosc-user.conf, outside the
# files hikari rewrites. Make sure mpv.conf still includes it.
include='include="~~/hikari-custom/uosc-user.conf"'
if [ ! -f "$cfg/mpv.conf" ]; then
	printf '%s\n' "$include" >"$cfg/mpv.conf"
	say "CREATED mpv.conf with the uosc-user include"
	changed=1
elif ! grep -qF 'hikari-custom/uosc-user.conf' "$cfg/mpv.conf"; then
	printf '\n# Personal uosc options; survive hikari updates (see hikari-custom/).\n%s\n' \
		"$include" >>"$cfg/mpv.conf"
	say "ADDED the uosc-user include to mpv.conf"
	changed=1
fi

if [ "$failed" -ne 0 ]; then
	say "DONE with failures; see $log"
	notify-send -a mpv 'hikari custom: patch failed' \
		"uosc changed after an update. Rebase the patches in $here/patches. See $log." \
		2>/dev/null || true
	exit 1
fi

if [ "$changed" -ne 0 ]; then
	say "DONE; all patches applied"
	notify-send -a mpv 'hikari custom: restored' \
		'Custom uosc patches were reapplied after the hikari update. Restart mpv if it is running.' \
		2>/dev/null || true
fi

exit 0
