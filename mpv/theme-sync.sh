#!/bin/bash
# Regenerate mpv's theme colors from the active Omarchy theme palette.
#
# Called on every Omarchy theme switch by
# ~/.config/omarchy/hooks/theme-set.d/60-mpv-theme.
# Restart any running mpv to pick up new colors.

set -euo pipefail

colors_file="${1:-$HOME/.local/state/omarchy/current/theme/colors.toml}"
out_file="${2:-$HOME/.config/mpv/theme.conf}"

if [[ ! -f $colors_file ]]; then
  echo "theme-sync: missing theme colors: $colors_file" >&2
  exit 1
fi

if ! command -v omarchy-theme-color >/dev/null 2>&1; then
  echo "theme-sync: omarchy-theme-color not found" >&2
  exit 1
fi

declare -A palette=()
while IFS=$'\t' read -r key value; do
  [[ -n $key && -n $value ]] && palette[$key]="$value"
done < <(omarchy-theme-color --file "$colors_file" --all)

color_of() {
  local fallback="$1" key value
  shift
  for key in "$@"; do
    value="${palette[$key]:-}"
    value="${value#\#}"
    value="${value,,}"
    if [[ $value =~ ^[0-9a-f]{6}$ ]]; then
      printf '%s\n' "$value"
      return 0
    fi
  done
  printf '%s\n' "$fallback"
}

darken() {
  local hex="$1" pct="$2"
  local r=$((16#${hex:0:2}))
  local g=$((16#${hex:2:2}))
  local b=$((16#${hex:4:2}))
  local keep=$((100 - pct))
  printf '%02x%02x%02x' \
    $(((r * keep + 50) / 100)) \
    $(((g * keep + 50) / 100)) \
    $(((b * keep + 50) / 100))
}

accent=$(color_of a7c080 accent blue color4 green foreground)
background=$(color_of 1a1713 background color0)
foreground=$(color_of d1c4a9 foreground color7)
green=$(color_of a7c080 green color2 accent)
red=$(color_of e67e80 red color1)
blue=$(color_of 7fbbb3 blue color4 accent)
orange=$(color_of e69875 orange yellow color3 accent)
curtain=$(darken "$background" 40)

out_dir=${out_file%/*}
if [[ $out_dir != "$out_file" ]]; then
  mkdir -p -- "$out_dir"
fi

tmp=$(mktemp "${out_file}.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT

cat >"$tmp" <<EOF
# Generated from the active Omarchy theme palette by theme-sync.sh.
# Do not edit by hand: this file is rewritten on every Omarchy theme switch.

osd-color="#${accent}"
osd-outline-color="#${background}"

script-opts-append=uosc-color=foreground=${accent},foreground_text=${background},background=${background},background_text=${foreground},curtain=${curtain},success=${green},error=${red},match=${blue},heatmap=${orange},window_border=${accent}
EOF

chmod 644 "$tmp"
if [[ -f $out_file ]] && cmp -s "$tmp" "$out_file"; then
  rm -f -- "$tmp"
  trap - EXIT
  exit 0
fi

mv -f -- "$tmp" "$out_file"
trap - EXIT
