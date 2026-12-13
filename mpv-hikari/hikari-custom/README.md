# hikari customisations: what survives an update, and how

hikari's installer owns `scripts/hikari-*.lua`, `scripts/uosc/` and
`script-opts/uosc.conf`. It replaces them on update. Everything in this folder
is user-owned, plus one include line in `mpv.conf`, so the customisations can
be put back automatically.

## Survival matrix

| Customisation | Where it lives | After a hikari update |
| --- | --- | --- |
| Glass bottom bar | `scripts/hikari-glass-bar.lua` | Kept: not in `hikari-installed.txt` |
| Bar settings | `script-opts/hikari_glass_bar.conf` | Kept: not a hikari file |
| uosc options (sizes, timeline, menus) | `hikari-custom/uosc-user.conf`, included from `mpv.conf` | Kept: `script-opts` overrides `script-opts/uosc.conf` |
| Compact menu code | `hikari-custom/patches/uosc-menu-max-*.patch` | Restored by `apply.sh` |
| Cursor autohide fix | `hikari-custom/patches/uosc-cursor-autohide.patch` | Restored by `apply.sh` |
| Espressuccin palette | `hikari-custom/patches/hikari-palettes-espressuccin.patch` | Restored by `apply.sh` |
| Selected palette colours | `hikari-palette.conf` | Kept: generated user file |
| Skip button geometry | `script-opts/hikari-skip.conf` | Kept: hikari's `KEPT_CONFS` |
| `ask=no` for continue watching | `script-opts/hikari-resume.conf` | Kept: hikari's `KEPT_CONFS` |
| `mpv.conf` user options | outside the `# >>> hikari` block | Kept: only the block is rewritten |
| `input.conf` user bindings | outside the `# >>> hikari` block | Kept: only the block is rewritten |
| uosc itself, hikari scripts | `scripts/uosc`, `scripts/hikari-*.lua` | Replaced (that is the update) |
| uosc's own conf | `script-opts/uosc.conf` | Replaced; personal values are not stored there |

`Ctrl+Left/Right = seek 85` is a hikari default, not a local edit.

## Normal update

1. Run the hikari installer as usual.
2. The `hikari-custom-patches.path` user unit notices the rewritten
   `hikari-installed.txt` and runs `apply.sh`. It reapplies the patches and
   sends a notification.
3. Start (or restart) mpv. `scripts/uosc` is read at load time, so a running
   mpv keeps the old code until restarted.

Check it with:

```sh
tail -n 20 ~/.config/mpv/hikari-custom/apply.log
systemctl --user status hikari-custom-patches.path
```

Run it by hand any time with:

```sh
~/.config/mpv/hikari-custom/apply.sh
```

## One-time install / after restoring this config

```sh
~/.config/mpv/hikari-custom/install.sh
```

This installs `systemd/hikari-custom-patches.{service,path}` into
`~/.config/systemd/user/`, enables both (the service also runs at login), and
applies the patches once.

## If a patch fails

A future hikari may bundle a newer uosc, or change `hikari-palettes.lua`. The
patch context then no longer matches; `apply.sh` logs `FAILED <file>` and shows
a desktop notification. The rest of the setup still works, just without that
one customisation.

To rebase:

1. Find the uosc version hikari now installs (`UOSC_URL` in the installer, or
   the uosc folder in the new hikari release).
2. Download that uosc release and extract it.
3. Regenerate the patch against the pristine file, for example:

   ```sh
   cd ~/.config/mpv
   diff -u --label a/scripts/uosc/elements/Menu.lua \
            --label b/scripts/uosc/elements/Menu.lua \
            /path/to/pristine/Menu.lua scripts/uosc/elements/Menu.lua \
     > hikari-custom/patches/uosc-menu-max-menu.patch
   ```

   Do the same for `main.lua`, `lib/cursor.lua` and `hikari-palettes.lua`.
   The marker strings in `apply.sh` must still appear in the patched files.
4. Run `apply.sh` and restart mpv.

Keep the marker comments (`hikari patch: ...`, `Hikari's skip/next-button
overlay`, `id = 'espressuccin'`) in the patches: `apply.sh` uses them to tell
whether a file is already patched.

## Files

```
hikari-custom/
├── apply.sh                  reapply everything (idempotent)
├── install.sh                install + enable the systemd units
├── uosc-user.conf            personal uosc options (included from mpv.conf)
├── patches/
│   ├── hikari-palettes-espressuccin.patch
│   ├── uosc-cursor-autohide.patch
│   ├── uosc-menu-max-main.patch
│   └── uosc-menu-max-menu.patch
├── systemd/
│   ├── hikari-custom-patches.path
│   └── hikari-custom-patches.service
└── apply.log                 created at run time
```
