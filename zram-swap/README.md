# zram-swap — consolidated memory fixes for this Omarchy box

Everything memory-related that used to be scattered across `audio-fix/`,
`etc/`, `systemd/`, `pipewire/` and `/tmp/opencode/omarchy-memory-fix/` now
lives here, with a reapply script for a **fresh Omarchy install** or after an
update resets the configs.

Target machine: HP EliteBook 840 G1, ~3.2 GiB RAM, btrfs root, zram swap.
**No hibernation, no `resume=` parameters, no mkinitcpio/boot rebuild, no
reboot required.**

## The problem this solves

Omarchy 4.6 shipped a memory stack that assumes a bigger machine with a disk
swapfile:

- zram sized to `ram/2` (1.6 GiB here) — its own config says a disk swapfile
  at `pri=0` absorbs overflow, but none existed;
- `systemd-oomd` with `ManagedOOMSwap=kill`, `SwapUsedLimit=90%`, PSI 60%/10s;
- `vm.swappiness=1` (overriding the old user value);
- `MemoryLow=768M` (~24% of this machine's RAM).

Result: once zram alone hit ~90% of 1.74 GiB, oomd killed Chrome/FDM/Foot.
The fix is the missing disk swapfile plus the tunings below.

## What is installed

| File (under `files/`) | Destination | Purpose |
|---|---|---|
| *(no swappiness file)* | — | **We deliberately leave swappiness to Omarchy: 100** on this <=16 GiB machine. `install.sh` retires any old 60-era override. See the section below. |
| `etc/systemd/zram-generator.conf.d/99-audio-lzo.conf` | `/etc/systemd/zram-generator.conf.d/` | Force `lzo-rle` (cheap CPU per swap page; protects the 0.8–2.1 GHz Haswell and the audio DSP). Harmless on 4.6, which now also defaults to `lzo-rle`. |
| `etc/systemd/oomd.conf.d/zz-user.conf` | `/etc/systemd/oomd.conf.d/` | Raise oomd thresholds to 95% swap / 80% PSI / 20 s. |
| `etc/systemd/system/{user.slice,user-.slice,user@.service}.d/zz-user-memory.conf` | matching `/etc/systemd/system/...` | Lower Omarchy's **hard** `MemoryMin=1G` to 256M and keep `MemoryLow=256M` on a 3.2 GiB machine. |
| `etc/security/limits.d/99-audio-memlock.conf.tpl` | `/etc/security/limits.d/99-audio-memlock.conf` | Unlimited memlock for the user (`__USER__` substituted at install). |
| `etc/systemd/system/user@.service.d/zz-user-memlock.conf` | matching `/etc/systemd/system/...` | Persistent `LimitMEMLOCK=infinity` for the user manager (runtime `set-property` cannot set this; `install.sh` also raises the live manager with `prlimit`). |
| `user/.config/systemd/user/{pipewire,pipewire-pulse}.service.d/limits.conf` | `~/.config/systemd/user/...` | `LimitMEMLOCK=infinity` so PipeWire can lock its buffers. |
| `user/.config/pipewire/pipewire.conf.d/99-realtime-mlock.conf` | `~/.config/pipewire/...` | `mem.allow-mlock` / `mem.mlock-all` — the audio graph cannot be paged out. |
| `swapfile.sh` | `/swap/swapfile` + fstab | 4 GiB nocow disk swap at `pri=0`. zram keeps `pri=100` and is used first. |
| `legacy/` | — | The original two `audio-fix/` scripts, kept verbatim for reference. They are outdated (assume zstd + swappiness 150) — don't run them. |

All drop-ins use a `zz-` prefix so they sort after Omarchy's `10-`/`20-`/`90-`
files and win, without editing any package-owned file.

## Usage

Fresh install, or after an Omarchy update:

```bash
sudo bash /mnt/media/Dots/zram-swap/install.sh
```

That runs all steps including the swapfile, live runtime properties, an audio
restart, and a final verification. It is idempotent — safe to re-run anytime.
Override the swapfile size with `SWAP_SIZE=6G sudo bash install.sh` if needed.

Just check status:

```bash
bash /mnt/media/Dots/zram-swap/verify.sh
```

Just recreate the swapfile:

```bash
sudo bash /mnt/media/Dots/zram-swap/swapfile.sh
```

Undo everything:

```bash
sudo bash /mnt/media/Dots/zram-swap/uninstall.sh
```

## Expected after install

- `swapon --show`: `/dev/zram0` @ pri 100 **and** `/swap/swapfile` 4G @ pri 0
  (Omarchy's newer low-RAM profile sizes zram to full RAM, ~3.2 GiB here)
- swap usage well under 90% (was ~92% at the time of the OOM kills)
- `sysctl vm.swappiness` = **100** (Omarchy's low-RAM profile; see below)
- zram algorithm `[lzo-rle]`
- oomd: `SwapUsedLimit=95%`, `DefaultMemoryPressureLimit=80%`, `...DurationSec=20s`
- `memory.min` **and** `memory.low` = `268435456` (256M) at `user.slice`, `user-1000.slice`, `user@1000.service`
- `session.slice` keeps Omarchy's own scaled floor of 12.5% of RAM (~436M)
- no new `systemd-oomd` kill entries in the journal

## Newer Omarchy low-RAM profile (Dec 2026)

Omarchy now ships, for machines under 9 GiB, `zz-omarchy-low-memory.conf`
(`MemoryMin=12.5%` on `session.slice` too), `95-omarchy-low-memory.conf`
(`zram-size = ram`, `compression-algorithm = zstd`) and
`zz-omarchy-low-memory.conf` in sysctl.d (`vm.swappiness=100`).

This folder still wins where it matters: our `99-audio-lzo.conf` sorts after
`95-...` so zram stays `lzo-rle`, our `zz-user-memory.conf` sets 256M floors,
and `session.slice` keeps Omarchy's own 12.5% floor. The disk swapfile is
untouched.

**Swappiness is intentionally NOT overridden anymore.** The old 60 was right
when zram used zstd and audio buffers could be paged in — compress/decompress
stalls glitched the DSP. Now zram uses `lzo-rle` and PipeWire's buffers are
mlocked (`VmLck ≈ 162 MB`, `VmSwap 0`), so those stalls cannot reach audio.
Swappiness 100 sends cold anonymous pages into full-RAM zram at ~3:1 instead
of evicting executable page cache to disk — the best use of 3.2 GiB.

If audio glitches ever return under load, fall back to 60 by creating
`/etc/sysctl.d/zzz-audio-tuning.conf` containing `vm.swappiness=60` and
running `sudo sysctl --system`.

## Honest caveat

3.2 GiB with Chromium (hundreds of processes), Ladybird, FDM and multiple
agents is genuinely overcommitted. These fixes stop the *unnecessary* kills
and stalls, but closing heavy tabs while listening to audio is still the real
long-term cure. TLP clamps this CPU to 0.8 GHz on battery, which triples the
cost of every swap event — stay on AC when doing memory-heavy work.
