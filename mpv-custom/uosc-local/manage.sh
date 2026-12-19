#!/usr/bin/env bash
# Maintain the locally patched uosc install.
#
#   ./manage.sh status        Show uosc version and patch state.
#   ./manage.sh patch         Reapply local patches to the installed uosc.
#   ./manage.sh update [VER]  Install latest uosc (or VER) and reapply patches.
#
# Local patches live in ./patches and apply relative to the mpv config dir.
set -euo pipefail

CONFIG_DIR="${MPV_CONFIG_DIR:-$HOME/.config/mpv}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PATCH_DIR="$SCRIPT_DIR/patches"
UOSC_DIR="$CONFIG_DIR/scripts/uosc"
FONTS=(uosc_icons.otf uosc_textures.ttf)

shopt -s nullglob
PATCHES=("$PATCH_DIR"/*.patch)

die() {
	printf 'error: %s\n' "$*" >&2
	exit 1
}

uosc_version() {
	sed -n "s/^local uosc_version = '\([^']*\)'.*/\1/p" "$UOSC_DIR/main.lua" | head -n 1
}

patch_state() {
	local patch_file="$1"
	if patch -p1 -d "$CONFIG_DIR" -R --dry-run --silent --force <"$patch_file" >/dev/null 2>&1; then
		echo "applied"
	elif patch -p1 -d "$CONFIG_DIR" --dry-run --silent --batch <"$patch_file" >/dev/null 2>&1; then
		echo "pending"
	else
		echo "conflict"
	fi
}

apply_all() {
	local failed=0 patch_file name state
	for patch_file in "${PATCHES[@]}"; do
		name="$(basename "$patch_file")"
		state="$(patch_state "$patch_file")"
		case "$state" in
		applied)
			echo "already applied: $name"
			;;
		pending)
			if patch -p1 -d "$CONFIG_DIR" --batch --no-backup-if-mismatch <"$patch_file"; then
				echo "applied: $name"
			else
				printf 'failed to apply: %s\n' "$name" >&2
				failed=1
				break
			fi
			;;
		*)
			printf 'does not apply cleanly: %s\n' "$name" >&2
			patch -p1 -d "$CONFIG_DIR" --dry-run --batch <"$patch_file" >&2 || true
			failed=1
			break
			;;
		esac
	done
	return "$failed"
}

cmd_status() {
	[ -f "$UOSC_DIR/main.lua" ] || die "uosc is not installed in $UOSC_DIR"
	echo "config: $CONFIG_DIR"
	echo "uosc:   $(uosc_version)"
	local patch_file
	for patch_file in "${PATCHES[@]}"; do
		printf '%-40s %s\n' "$(basename "$patch_file")" "$(patch_state "$patch_file")"
	done
}

cmd_patch() {
	[ -f "$UOSC_DIR/main.lua" ] || die "uosc is not installed in $UOSC_DIR"
	[ "${#PATCHES[@]}" -gt 0 ] || die "no patches found in $PATCH_DIR"

	local patch_file state need=0
	for patch_file in "${PATCHES[@]}"; do
		state="$(patch_state "$patch_file")"
		if [ "$state" = "conflict" ]; then
			printf 'does not apply cleanly: %s\n' "$(basename "$patch_file")" >&2
			patch -p1 -d "$CONFIG_DIR" --dry-run --batch <"$patch_file" >&2 || true
			die "patch conflict; port the local patch to the new uosc and regenerate it"
		fi
		if [ "$state" = "pending" ]; then need=1; fi
	done

	if [ "$need" -eq 0 ]; then
		echo "All local patches are already applied."
		return 0
	fi

	local backup
	backup="$(mktemp -d)"
	cp -a "$UOSC_DIR" "$backup/uosc"
	if ! apply_all; then
		rm -rf "$UOSC_DIR"
		cp -a "$backup/uosc" "$UOSC_DIR"
		rm -rf "$backup"
		die "patch failed; restored previous $UOSC_DIR"
	fi
	rm -rf "$backup"
}

cmd_update() {
	local version="${1:-latest}"
	local url
	if [ "$version" = "latest" ]; then
		url="https://github.com/tomasklaen/uosc/releases/latest/download/uosc.zip"
	else
		version="${version#v}"
		url="https://github.com/tomasklaen/uosc/releases/download/$version/uosc.zip"
	fi

	for c in curl unzip patch; do
		command -v "$c" >/dev/null 2>&1 || die "missing dependency: $c"
	done
	[ "${#PATCHES[@]}" -gt 0 ] || die "no patches found in $PATCH_DIR"

	tmp="$(mktemp -d)"
	trap 'rm -rf "$tmp"' EXIT

	echo "Downloading uosc ($version)..."
	curl -fsSL --retry 3 -o "$tmp/uosc.zip" "$url" || die "download failed: $url"
	unzip -q "$tmp/uosc.zip" -d "$tmp/extract" || die "could not extract uosc archive"
	[ -f "$tmp/extract/scripts/uosc/main.lua" ] || die "archive does not contain scripts/uosc"

	# Back up the current install so a failed patch can be rolled back.
	mkdir -p "$tmp/backup/scripts" "$tmp/backup/fonts"
	local have_old_uosc=0 f
	if [ -d "$UOSC_DIR" ]; then
		cp -a "$UOSC_DIR" "$tmp/backup/scripts/uosc"
		have_old_uosc=1
	fi
	for f in "${FONTS[@]}"; do
		if [ -f "$CONFIG_DIR/fonts/$f" ]; then
			cp -a "$CONFIG_DIR/fonts/$f" "$tmp/backup/fonts/$f"
		fi
	done

	# Install the clean upstream files. script-opts/uosc.conf is never touched.
	mkdir -p "$CONFIG_DIR/scripts" "$CONFIG_DIR/fonts"
	rm -rf "$UOSC_DIR"
	cp -a "$tmp/extract/scripts/uosc" "$UOSC_DIR"
	for f in "${FONTS[@]}"; do
		if [ -f "$tmp/extract/fonts/$f" ]; then
			cp -a "$tmp/extract/fonts/$f" "$CONFIG_DIR/fonts/$f"
		fi
	done

	if ! apply_all; then
		rm -rf "$UOSC_DIR"
		if [ "$have_old_uosc" -eq 1 ]; then
			cp -a "$tmp/backup/scripts/uosc" "$UOSC_DIR"
		fi
		for f in "${FONTS[@]}"; do
			if [ -f "$tmp/backup/fonts/$f" ]; then
				cp -a "$tmp/backup/fonts/$f" "$CONFIG_DIR/fonts/$f"
			fi
		done
		die "local patches failed on uosc $version; restored previous uosc"
	fi

	echo "uosc updated to $(uosc_version) with local patches applied."
}

case "${1:-}" in
status) cmd_status ;;
patch) cmd_patch ;;
update) shift; cmd_update "${1:-latest}" ;;
*)
	echo "Usage: $(basename "$0") {status|patch|update [version]}" >&2
	exit 2
	;;
esac
