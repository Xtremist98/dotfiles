# mpv config

Backup of `~/.config/mpv` (mpv-youtube-layout + opensubs, folder browser,
Omarchy theme palette, yellow subtitles).

## Restore

    cp -a /mnt/media/Dots/mpv/. ~/.config/mpv/

Also restore the theme-switch hook so mpv keeps following Omarchy themes:

    mkdir -p ~/.config/omarchy/hooks/theme-set.d
    cp -a /mnt/media/Dots/mpv/60-mpv-theme ~/.config/omarchy/hooks/theme-set.d/

## UI (mpv-youtube-layout)

Controller: `scripts/mpv-youtube-layout.lua` from
<https://github.com/Camren584/mpv-youtube-layout> (v1.3.0), with local edits:

- Full Omarchy theming: text follows the live foreground color, while
  icons, progress bars, sliders, switches, selections, and active controls
  use the live accent color.
- Themed idle launch screen whenever mpv starts without media (app menu,
  desktop entry, or `mpv`): a large filled play button with "Drag and Drop
  something or URL". Click the button or press **o** to open the folder
  browser; dropping or loading a file or URL starts playback and dismisses
  the screen. Set by `idle=yes` in `mpv.conf`.
- Folder browser (`o`) with playlist adds, folder playlists, parent
  navigation, and local prev/next navigation (`P` / `N`).
- Opensubs results and status messages render in the controller menu
  (**Settings → Subtitles/CC → Search online subtitles**; **b** still works).
- Subtitle lift above the controls accounts for `sub-scale`, so styled text
  captions clear the timeline at any window size.

Only `osc=no` is required; `mpv.conf` also sets `osd-bar=no`, `border=no`,
`keep-open=yes`. The controller supplies its own keyboard and mouse bindings;
`input.conf` holds only extra custom bindings. If upgrading the controller
from upstream, re-apply the local theme, browser, navigation, and opensubs
edits.

## Folder browser and adjacent navigation

Press **o** (or right-click → **Open file or folder**) to open the folder
browser. It starts in the current local file's directory; with no local file
open it uses `defaultDirectory` (`/mnt/media/Music-Video`), falling back to
your home folder and then `/`.

- **Enter**: open the selected folder, file, or playlist.
- **Right**: enter the selected folder.
- **Left** or header back button: go to the parent folder (closes at `/`).
- **Shift+Enter**: add the selected file, folder, or playlist to the playlist.
- **Ctrl+Enter**: open the selected file or folder as a replacement playlist.
- **+** row button: add that row to the playlist.
- **Esc**: close the browser. **Up/Down** or mouse wheel moves the selection.

The browser lists folders, loadable video/audio/image files, and playlists in
natural order. Hidden/dot files are omitted unless `showHiddenFiles=yes`.

When the playlist has more than one item, **P** / **N** move through the
playlist. Otherwise they step through naturally sorted loadable media files
in the current local folder; the previous/next toolbar buttons appear for
local files too. Navigation wraps only when `loop-playlist` is enabled. With
no wrap, **N** at the last file reports "Last file in folder", while **P** at
the first file restarts the current file.

Options live in `script-opts/mpv-youtube-layout.conf`:

    defaultDirectory=/mnt/media/Music-Video
    showHiddenFiles=no

## Theme colors

`mpv.conf` includes the generated `theme.conf` (`include=~~/theme.conf`).
`theme-sync.sh` writes that file from the active Omarchy theme's `colors.toml`
using `omarchy-theme-color`:

- `accent` → seek/progress fill, active controls, icons, sliders, switches,
  scrollbars, selections, and highlights (`seekbarFgColor`)
- `background` → controller surfaces/menus/overlays (`surfaceColor`) and OSD
  outline
- `foreground` → all controller text (`textColor`) and built-in OSD text
- `blue` → timestamps, chapter chips, stats bars, volume-boost segment
  (`infoColor`)
- `green` → final stats graph bar/highlights (`successColor`)

Colors are converted to ASS `BBGGRR` byte order. Each palette role is written
as its own `script-opts-append` line in `theme.conf`; keep them on separate
lines when editing (a comma-separated list would be parsed as one value by
mpv's append option).

Yellow subtitles stay fixed (`sub-color="#FFFFE600"`) and are not
theme-driven. The `theme-set` hook at
`~/.config/omarchy/hooks/theme-set.d/60-mpv-theme` runs `theme-sync.sh` after
every Omarchy theme change. Restart mpv to pick up a new theme; regenerate
manually with:

    ~/.config/mpv/theme-sync.sh

## Opensubs

`scripts/opensubs.lua` integrates with the controller menu
(**Settings → Subtitles/CC → Search online subtitles**; **b** also works).
Config lives in `script-opts/opensubs.conf`; downloads are cached in
`~/.config/mpv/subtitles` for streams/read-only paths (`cache_dir`, `auto=off`,
`key=b`). `auto=off` keeps automatic downloads disabled.
