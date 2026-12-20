#!/usr/bin/env bash
# Clean up empty uploader folders left in yt-dlp's temp tree.
# Called by yt-dlp's after_move hook after a successful download has been
# moved to its final home under /mnt/media/YouTube.

temp_root=/mnt/media/YouTube/.incomplete

[ -d "$temp_root" ] || exit 0

# Remove every now-empty directory under the temp root, including leftovers
# from earlier downloads. -mindepth 1 keeps the temp root itself.
find "$temp_root" -mindepth 1 -depth -type d -empty -delete 2>/dev/null || true

exit 0
