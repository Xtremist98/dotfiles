# rtkit — realtime scheduling for PipeWire

**Short answer: install nothing, configure nothing.** There are no post-install
settings for rtkit. Do not create `/etc/rtkit.conf`, do not add a systemd
drop-in, do not add your user to a group, do not `systemctl enable` it.

On a fresh Omarchy install you do not even install it by hand:

- `/usr/share/omarchy/install/omarchy-base.packages` line 132 lists `rtkit`,
  so the base install already pulls it in.
- Migration `1789747667.sh` ("Install rtkit so PipeWire gets realtime
  priority") runs `omarchy-realtime-repair`, which raises hard `RLIMIT_RTTIME=0`
  limits, installs rtkit, then re-checks. It ran on this box 2026-10-30.

So: after a fresh install + dots restore, just confirm it is there with
`pacman -Q rtkit`. Nothing else to do.

## Why it looks "disabled" but is fine

```
systemctl cat rtkit-daemon.service  ->  Type=dbus
                                        BusName=org.freedesktop.RealtimeKit1
```

Because it is D-Bus activated, `systemctl is-enabled rtkit-daemon` reporting
`disabled` **is the correct steady state**. Never "fix" it with
`systemctl enable`.

It starts on demand: pipewire asks for RT, D-Bus spawns the daemon, the daemon
grants the scheduling change, and it goes idle again.

No config file exists on Arch (`pacman -Ql rtkit` shows no `/etc/rtkit.conf`),
and `/etc/systemd/system/rtkit-daemon.service.d/` does not exist. That is stock
and correct. No `realtime-privileges` package and no group membership needed —
authorisation goes through polkit action `org.freedesktop.RealtimeKit1` with
`allow_active=yes` / `allow_any=no` (an active local session is enough).

## What rtkit actually does (it is NOT the mlock half)

Live caps, read from D-Bus:

| Setting | Value |
| --- | --- |
| `MaxRealtimePriority` | 20 |
| `MinNiceLevel` | -15 |
| `RTTimeUSecMax` | 200000 (200 ms) |

`/usr/share/pipewire/pipewire.conf` asks `libpipewire-module-rt` for
`nice.level = -11` and `rt.prio = 88`. rtkit silently clamps `88 -> 20`. Nothing
to change; that is normal and already verified working:

- `data-loop.0` thread: `SCHED_RR | SCHED_RESET_ON_FORK`, priority 20
- pipewire main thread: nice -11
- journal: `rtkit-daemon: Successfully made thread ... RT at priority 20`

One rule: do **not** raise `rt.time.soft` above `200000` anywhere (no local
module-rt override exists today, and none is needed). rtkit refuses a request
above `RTTimeUSecMax`, and without RT the audio graph falls back to
`SCHED_OTHER` and xruns under load — which is the exact bug rtkit exists to
prevent.

Also leave Omarchy's `HYPRLAND_NO_RT=1` alone (exported by
`/usr/share/omarchy/default/uwsm/default:13`). Hyprland 0.57 asks rtkit for RT,
gets the same 200 ms budget, and the kernel SIGKILLs the compositor at the
first watchdog break. Do not set it to 0.

## mlock is a separate thing — three files, all present in this tree

rtkit handles **scheduling**. Pinning the audio graph in RAM is handled
entirely by memlock settings, which have nothing to do with rtkit:

1. `pipewire.conf.d/99-realtime-mlock.conf`

   ```ini
   context.properties = { mem.allow-mlock = true
                          mem.mlock-all  = true }
   ```

2. `systemd/user/pipewire.service.d/limits.conf`
   `systemd/user/pipewire-pulse.service.d/limits.conf`

   ```ini
   [Service]
   LimitMEMLOCK=infinity
   ```

3. `etc/security/limits.d/99-audio-memlock.conf`

   ```
   linuxer soft memlock unlimited
   linuxer hard memlock unlimited
   ```

All three are **required** — file 1 alone is not enough, because the unit-level
MEMLOCK ceiling overrides what the process asks for, and the kernel's per-user
limit from file 3 caps the unit. Skip 2 or 3 and `mlockall` fails with ENOMEM
and the journal logs `could not mlockall`.

> **Watch the username in file 3:** it is hardcoded to `linuxer`. Omarchy's
> installer asks for a username, so if the new install uses a different one,
> edit both lines before copying, or the limit silently applies to nobody.

The user manager also caps children, so on an existing session you may need:

```bash
sudo prlimit --pid $(pgrep -u $USER -x systemd | head -1) --memlock=unlimited:unlimited
```

(use the word `unlimited`; `infinity` fails to parse there).

Verify after restoring: `VmLck` should be ~160 MB and `VmSwap` 0 for the
pipewire process, `systemctl --user show pipewire -p LimitMEMLOCK` = `infinity`,
and zero `could not mlockall` lines since boot.

> **Note:** pinning ~160 MB is a deliberate trade on this 3.2 GiB box — it stops
> memory pressure from stalling the HeSuVi/EQ chain. If RAM ever gets tight,
> this is one of the first knobs to reconsider.

## Tree map — where each file goes on a restore

Paths are relative to the `pipewire/` backup tree (the parent of this
`pipewire.conf.d/` directory). `systemd/user/` mirrors
`~/.config/systemd/user/` and `etc/` mirrors `/etc/` — nothing is invented.

| In this tree | Goes to |
| --- | --- |
| `pipewire.conf.d/01-paramatric-eq.conf` (wired chain, `headphone.txt`) | `~/.config/pipewire/pipewire.conf.d/` |
| `pipewire.conf.d/01-parametric-eq-soundcore.conf` (buds chain, `soundcore.txt`) | `~/.config/pipewire/pipewire.conf.d/` |
| `pipewire.conf.d/02-hesuvi-surround.conf` | `~/.config/pipewire/pipewire.conf.d/` |
| `pipewire.conf.d/03-hp-speaker-tuning.conf` | `~/.config/pipewire/pipewire.conf.d/` |
| `pipewire.conf.d/99-lock-quantum.conf` | `~/.config/pipewire/pipewire.conf.d/` |
| `pipewire.conf.d/99-realtime-mlock.conf` | `~/.config/pipewire/pipewire.conf.d/` |
| `headphone.txt` (wired-headphone EQ curve) | `~/.config/pipewire/` |
| `soundcore.txt` (Bluetooth-buds EQ curve) | `~/.config/pipewire/` |
| `atmos.wav` (HeSuVi IR) | `~/.config/pipewire/` |
| `systemd/user/pipewire.service.d/limits.conf` | `~/.config/systemd/user/pipewire.service.d/` |
| `systemd/user/pipewire-pulse.service.d/limits.conf` | `~/.config/systemd/user/pipewire-pulse.service.d/` |
| `systemd/user/laptop-audio-route.service` | `~/.config/systemd/user/` |
| `etc/security/limits.d/99-audio-memlock.conf` | `/etc/security/limits.d/` (**ROOT**, edit username) |

The router script is one level up: `../local/bin/laptop-audio-route` →
`~/.local/bin/laptop-audio-route` (mode 755).

`/etc/security/limits.d/` needs `sudo mkdir -p` first if it does not exist yet.

After copying:

```bash
chmod 755 ~/.local/bin/laptop-audio-route
systemctl --user daemon-reload
systemctl --user enable --now laptop-audio-route.service
systemctl --user restart pipewire pipewire-pulse wireplumber
```

Restarting all three together matters — restarting pipewire alone leaves the
session daemons pointing at dead sockets. Do not restore the absolute
`default.target.wants/laptop-audio-route.service` symlink from this tree; it
points at `/home/linuxer/...`. Let `systemctl --user enable` create it.

## Automatic EQ switching (current design)

Two parametric-EQ chains are loaded at startup:

| Chain | Input sink | Playback node | EQ file |
| --- | --- | --- | --- |
| wired headphones | `eq_input` | `eq_output` | `headphone.txt` |
| Bluetooth buds | `eq_bt_input` | `eq_bt_output` | `soundcore.txt` |

`laptop-audio-route` moves the HeSuVi playback stream between the two input
sinks:

- wired headphones only → `eq_input`
- Bluetooth buds → `eq_bt_input`
- both connected → buds win (`eq_bt_input`)
- KEF USB → direct, no EQ chain
- internal speakers → `hp_speaker_tuning`

`libpipewire-module-parametric-equalizer` reads `equalizer.filepath` only when
the module is loaded, so the chains cannot swap files at runtime. Both are
therefore loaded all the time; switching is one stream move, not a service
restart, and app streams/volume stay on the HeSuVi sink.

`02-hesuvi-surround.conf` deliberately no longer sets `node.dont-move` on the
HeSuVi playback node. WirePlumber ignores PulseAudio metadata moves on
`dont-move` nodes, which would leave the wrong EQ curve active. Loop
protection remains `node.target = "eq_input"` plus
`node.dont-fallback = true`; the router never moves that stream to a virtual
sink. The custom hook `find-device-target-for-eq.lua` matches both
`eq_output` and `eq_bt_output` and keeps each on a real device, never a
virtual filter-chain sink.

### Live test (2026-12-09)

With the wired jack occupied: connecting the Soundcore buds moved the feed to
`eq_bt_input`; disconnecting moved it back to `eq_input`. Both-connected
therefore uses `soundcore.txt`. The Bluetooth node stayed `sbc_xq`, 48 kHz,
S32LE, `node.latency = 2048/48000`, with zero xruns.

## Backup verification (2026-12-09)

These are byte-identical to the live files (`cmp -s`):

- `pipewire.conf.d/01-paramatric-eq.conf`
- `pipewire.conf.d/01-parametric-eq-soundcore.conf`
- `pipewire.conf.d/02-hesuvi-surround.conf`
- `pipewire.conf.d/03-hp-speaker-tuning.conf`
- `headphone.txt`
- `soundcore.txt`
- `../local/bin/laptop-audio-route`
- `../wireplumber/local/share/wireplumber/scripts/linking/find-device-target-for-eq.lua`
- `systemd/user/laptop-audio-route.service`

The WirePlumber drop-ins (`50-bluez-sbcxq.conf`,
`bluetooth-a2dp-autoconnect.conf`, `60-eq-output-device-target.conf`,
`kef-lsx-no-suspend.conf`) and the PipeWire/mlock files
(`99-lock-quantum.conf`, `99-realtime-mlock.conf`, `limits.conf`) are synced
as well; the earlier trailing-newline drift on `50-bluez-sbcxq.conf` is gone.

## Historical EQ files

`cheapbuds.txt`, `cheapbuds2.txt`, `cheapbuds-hd800s.txt`,
`soundcore-honey.txt`, `soundcore-spacious.txt`, and `eq.txt` are kept as
alternative curves. They are not referenced by either active chain. The old
"one global EQ" caveat no longer applies: the active curves are
`headphone.txt` and `soundcore.txt`, one per chain.
