# Phase 17.1 boot experience — GRUB/Plymouth refinement (2026-12-16)

ISO: `build/iso/GeniusROS-runtime-test-amd64.iso`
SHA256 `cba1272e85c03eb06f288121ddfb08cd87c0f14affaa123ea1f8e1a13ef2d41c`,
1.8 GiB, ZSTD squashfs (1 MiB blocks). Previous ISO preserved as
`build/iso/GeniusROS-runtime-test-amd64-20261216-prev.iso`
(SHA256 `3e5aa8be…`). Only `geniusros-branding` changed (0.1.4-dev →
0.1.5-dev); no Shell/Nautilus/Control Center rebuild. Runtime audit
`PASS=45 FAIL=0`.

## Before → After

### GRUB (`usr/share/grub/themes/geniusros/theme.txt`, only file before)

| Aspect | Before | After |
|---|---|---|
| Logo | none (text title top-left) | centered 128px GeniusROS mark (rasterized from existing SVG) |
| Title | `"GeniusROS 0.1.0-dev"` (stale) | centered "GeniusROS" + "0.1.5-dev" subtitle |
| Menu | 60% box, 36px items, color-only selection | centered 600px menu, 44px items, blue highlight bar (`select_*.png` 9-slice) + white selected text |
| Help text | `Use ↑ and ↓ keys…` (missing glyphs in VBox) | ASCII-only `Select with arrow keys, then press Enter` |
| Countdown | none visible | three `@TIMEOUT_NOTIFICATION_LONG/MIDDLE/SHORT@` labels (GRUB gfxmenu substitutes per remaining-time range; verified present in shipped `gfxmenu.mod`) |
| Canvas | terminal box referencing nonexistent `terminal_box_*.png` | fixed `gfxmode=1024x768` + `gfxpayload=keep` + `insmod png` in ISO grub.cfg; layout designed for that canvas, labels %-width centered |
| Timeout | 5 s | 5 s (unchanged — no added delay) |

### Plymouth (`geniusros.plymouth`, two-step before and after)

| Aspect | Before | After |
|---|---|---|
| Logo | none (no image assets at all) | centered `watermark.png` (256px, from same SVG) |
| Animation | progress bar only | progress bar + 12-frame dot-ring throbber (`animation-0001..0012.png`, ~0.9 KB each, generated) |
| Layout | defaults (0.5/0.5) | watermark .40, bar/throbber .63, dialog/title .382 (spinner-theme geometry) |
| Colors | bg `#0d1117`, bar `#21262d/#58a6ff` | unchanged — already matched GRUB `desktop-color`, so GRUB→Plymouth handoff has no background jump |
| Modes | boot/shutdown/reboot only | + updates/system-upgrade/firmware-upgrade/system-reset sections (same proven keys as stock spinner theme) |
| Prompts/failures | default dialog | unchanged dialog placement keys only — password/emergency messages not suppressed (`SuppressMessages` only in update modes, as stock) |

Total new asset weight: ~30 KB. No new dependencies, no duplicate themes.

## Boot performance (measured offline; live vs installed kept separate)

Measured in this environment (no VirtualBox access from the agent):

- Kernel `vmlinuz-7.0.0-48-generic`: 17 MB. Initramfs: 87 MB,
  `COMPRESS=zstd`, 2226 entries, casper scripts present
  (`scripts/casper`, autologin/desktop hooks), Plymouth + new geniusros
  theme verified inside via `lsinitramfs` in chroot.
- `systemd-analyze --root=<runtime-rootfs> verify default.target` → rc=0,
  no errors (unit graph valid offline).
- Squashfs: ZSTD, 1 MiB blocks, inodes+fragments compressed, 1.6 GiB.
- ISO build active time ~90 s (script-reported 10469 s includes host
  suspend/clock jumps between packaging steps — not build work).

Live-ISO boot path: GRUB (5 s timeout) → kernel → initramfs/casper
(squashfs loop-mount + decompress) → switch-root → systemd →
GDM autologin → GNOME. Live boot is inherently slower than installed
(decompression + casper copies); trimming the generic Ubuntu initramfs
module set is hardware-dependent and deferred. **Not measured here:**
actual firmware→desktop wall time in VirtualBox (no VM access from the
agent shell, no QEMU installed). To capture on the VM after boot:

```bash
systemd-analyze blame | head -20
systemd-analyze critical-chain
journalctl -b -o short-monotonic | head -40
```

## Correction round (VBox feedback on the first 17.1 ISO)

VBox showed: faint default GRUB title, small/pixelated text, corrupted
overlapping countdown labels, dated selection border, stale version,
and Plymouth falling back to duplicated systemd text messages.

GRUB fixes (theme v2, branding 0.1.6-dev):

- Default title removed explicitly (`title-text: ""`, title color = bg).
- Real PF2 fonts generated with `grub-mkfont` from Ubuntu-R
  (regular + `--bold`): `Ubuntu Regular 14/20`, `Ubuntu Bold 20/32`
  registered names verified in the PF2 files; loaded via `loadfont`
  in the ISO grub.cfg; exact sizes per role (no bitmap scaling).
- Countdown: the three `@TIMEOUT_NOTIFICATION_*@` labels overlapped —
  replaced with the supported mechanism, one `progress_bar` widget
  with `id = "__timeout__"`.
- Selection: flat slices replaced with rounded pill slices
  (cairo-generated arcs, 2px accent border + translucent fill).
- Layout tightened (112px logo, 32px title, 20px menu items at 56px
  height, bar+help below).
- Version label removed from GRUB entirely — single authoritative
  source is `geniusros-branding/DEBIAN/control` (nothing to go stale).

Plymouth root-cause investigation (initrd inspected, not assumed):
plugin (`two-step.so`), renderers (`drm.so`, `frame-buffer.so`), theme
files, fonts and casper scripts are all present in the initramfs, and
`quiet splash` is on the cmdline. The theme differed from the proven
stock spinner theme by missing the standard dialog asset set
(`bullet/entry/lock/keyboard/capslock/keymap-render.png`) and having
no explicit Font — a theme-load failure there degrades two-step to
the text/details fallback, which prints systemd status to the console
(duplicated/concatenated when the VT is contended). Fixes: generated
original dialog assets in the accent style, explicit
`Font=Ubuntu 12` / `TitleFont=Ubuntu 28` (Ubuntu font is the one the
initramfs hook installs as default sans), and verified the complete
set lands in the rebuilt initramfs via `lsinitramfs`. No log
suppression added and no services disabled; `DeviceTimeout` and
`UseSimpledrm` defaults untouched. **Definitive confirmation still
needs a VBox boot** — if text fallback persists there, grab
`journalctl -b -p warning..err | grep -i plymouth` in the VM (may be
VMSVGA DRM modeset failure, in which case frame-buffer fallback
behavior in plymouthd is the next lever).

ISO ownership: `build-dev-iso.sh` now derives the output owner from
the repository directory owner (stable under direct root invocation,
where `SUDO_UID` is unset), auto-repairs ownership of ISO/log outputs
after `sudo -v`, chowns staging files to the same target, and keeps
the preflight checks as a final guard. Verified: ISO built as root is
owned by the dev user. Existing root-owned outputs were chowned back.

New ISO: SHA256 `82da74613ebbb48c2115171aee17a9744d703ab82284254e32e8d521de350e44`,
1.8 GiB, build 90 s, El Torito BIOS+UEFI OK, theme assets + PF2 +
loadfont lines verified inside the ISO. Previous ISOs preserved in
`build/iso/` (`-prev`, `-phase17.1-pre`, `-bootv1`).

## Correction round 2 (VBox: v2 GRUB theme rejected; Plymouth logo oversized)

VBox on the v2 ISO: GRUB showed the default GNU GRUB 2.14 menu (custom
theme entirely missing) despite all assets being present in the ISO;
Plymouth graphical logo rendered (round-1 fix confirmed by user) but
oversized, spinner not clearly visible.

GRUB root-cause analysis (gfxmenu.mod property strings extracted and
checked: every v2 property name exists, `__timeout__` present; PF2
registered names verified in-file). Remaining suspects, both fixed:
(1) `loadfont` was placed **before** `terminal_output gfxterm` —
canonical Ubuntu order loads fonts after the terminal is up; fonts
therefore never registered, font lookups in the theme failed, and
gfxmenu rejected the whole theme. (2) `title-text: ""` empty string.
Fixes: restore the v1-proven structure/order, `loadfont` after
`terminal_output gfxterm`, `title-text: " "` (space) to suppress the
default title, countdown via the supported `progress_bar`
`id = "__timeout__"` (the `@TIMEOUT_NOTIFICATION_*@` labels overlapped
in v1), rounded pill selection slices, no version label (single
source = `DEBIAN/control`). Recorded in `AGENTS.md` §4.

Plymouth v3: watermark is now a 320x200 composite (110px logo +
GeniusROS wordmark) instead of a 256px logo alone; throbber frames
regenerated at 64x64 with a brighter comet trail. Dialog assets and
Font keys from round 1 kept (VBox-confirmed working).

ISO ownership (permanent): `build-dev-iso.sh` derives the output owner
from the repository directory owner (stable under root invocation,
where `SUDO_UID` is unset), auto-repairs ISO/log ownership after
`sudo -v`, writes to a temp ISO, validates, then atomically replaces.
Verified: ISO built **as root** is owned by the dev user.

New ISO: SHA256 `57158533f9c93c62798634e3b6a0b6bb14bee30ac41d511c78d877f8334a88b8`,
1.8 GiB, 125 s, El Torito OK, loadfont-after-terminal_output and
title-space verified inside the ISO grub.cfg/theme.txt. Branding
0.1.7-dev only; audit PASS=45 FAIL=0. Fallbacks preserved
(`-prev`, `-phase17.1-pre`, `-bootv1`, `-bootv2`).

Casper outstanding changes reviewed and committed separately
(`e9ec406`): live hostname/DNS fixes, apt-cache guards, live-session
systemd skips — casper `26.04.2+geniusros1` was already in the runtime
rootfs and is preserved in this ISO.

## Infinity logo round (authoritative assets + automated generation)

The official GeniusROS Infinity marks in
`packages/geniusros-branding/assets/logos/` (`geniusros-infinity.svg`,
`geniusros-infinity-monochrome.svg`) are now the single source for every
logo-derived variant. `scripts/build-branding.sh` runs
`assets/generate-assets.py` (GdkPixbuf/cairo) to regenerate, into the
package tree: GRUB `logo.png` (256px), Plymouth `watermark.png`
(110px Infinity logo + wordmark composite), pixmap logos
(`geniusros-logo{,-dark,-light,-mono}.svg`,
`geniusros-control-center.svg`), the symbolic category icon
(monochrome, sparkle stroke converted to `currentColor`), and hicolor
app icons `geniusros`/`geniusros-desktop` (scalable SVG + PNG
16–256px — the latter also fixes `Icon=geniusros-desktop` resolution,
which previously had no matching file). The build then stages the tree
**without** `assets/` and fails if any `assets/` path appears in the
.deb (verified: 85 branding files in the deb, zero `assets/` content).
Version single source remains `DEBIAN/control` (now 0.1.8-dev).
Windows `Zone.Identifier` junk files found beside the sources were
deleted.

New ISO: SHA256 recorded in the delivery report, ZSTD, built as root
and owned by the dev user (ownership hardening verified again).
Previous ISOs preserved (`-bootv3` = pre-Infinity v3 build).

## Layout correction round (VBox: v3 renders but layout unacceptable)

VBox confirmed the v3 GRUB theme renders. Layout defects and fixes:

- **Logo rendered at 256px, off-center:** the theme box was 112px but
  GRUB draws theme images at natural size. `logo.png` is now generated
  at exact display size: Infinity artwork alpha-bbox-trimmed and
  centered on a 128x128 canvas (the SVG viewBox has uneven transparent
  padding), placed at `left=448` (center 512). Same trim/center logic
  feeds the Plymouth watermark logo element.
- **Wordmark overlap risk:** with the 256px render, logo bottom reached
  y=320, overlapping title (192) and menu (258). Now: logo 64..192,
  title 204..236, menu 262..388, timeout bar 406..414, help 430..448
  (all gaps >=12px, verified numerically).
- **Selection corners broken:** v2 slices were hand-drawn per tile and
  seams mismatched. V4 slices are cropped from one rendered 640x56
  pill (radius 12, 2px accent border, translucent fill), guaranteeing
  continuous corners/edges; highlight occupies exactly one 56px row
  (menu height 126 = 2*56 + 14 spacing).
- **Alignment:** logo, wordmark, menu, timeout bar and help all centered
  on x=512 (labels full-width centered; menu 192+640/2; bar 372+280/2).
- **Fonts:** exact-size PF2s per role (Regular 14 help, Regular/Bold 20
  menu, Bold 32 title) — no bitmap scaling.
- **Countdown:** `progress_bar id="__timeout__"` widened to 280x8,
  centered under the menu; visible throughout the 5s timeout.

Validation before ISO build: layout preview rendered with the actual
assets/coordinates (`build/logs/grub-layout-preview-v4.png`) plus a
bounding-box checker (centers all 512, gaps >=12px, rows end exactly
at menu bottom) — all checks pass; preview inspected visually.

## Final polish round (VBox: v4 renders; proportions still off)

VBox confirmed v4 + Infinity render. Remaining defects and fixes
(single consolidated ISO, branding 0.1.10-dev only):

- **Selection highlight too tall, rows too close:** rows are now a
  compact 48px (`item_height=48`, spacing 16, padding 18) with slices
  re-cropped from a rendered 640x48 pill (12px corners) so the
  highlight occupies exactly one row with continuous corners.
  Menu fonts bumped to exact-size PF2 22px (Regular/Bold) for
  readability inside the shorter rows.
- **Countdown bar too thick:** `progress_bar` height 8->5px
  (`border_width` does not exist in GRUB 2.14 gfxmenu — verified in
  module strings; height is total). Bar widened to 280px, centered,
  20px below the menu and 21px above the help text.
- **Plymouth spinner invisible in screenshot:** throbber frames
  regenerated at 96x96 with brighter comet trail (head alpha 1.0,
  trail >=0.35) at the same .63 anchor; watermark/wordmark and dialog
  assets unchanged from the VBox-confirmed round.
- **Layout preview v5** (`build/logs/grub-layout-preview-v4.png`
  predecessor, v5 rendered same way): all centers x=512, gaps
  logo->title 12, title->menu 26, menu->bar 20, bar->help 21px;
  inspected visually — balanced, no overlaps.

Black-screen interval (~2s GRUB -> Plymouth): `gfxpayload=keep`
already avoids a mode reset at kernel handover. The remaining gap is
initramfs DRM bring-up (udev coldplug loads `vboxvideo`, Plymouth's
DRM renderer waits for `/dev/dri/card*` within its 8s DeviceTimeout)
plus the inherent initramfs-quit -> systemd plymouth-start restart
after switch_root. No safe parameter removes this without hiding
diagnostics or forcing a specific renderer; left as-is and documented
rather than papered over. Exact split is measurable in-VM via
`journalctl -b -o short-monotonic` around `plymouth-start.service`.

## Limitations / needs VBox visual confirmation

- GRUB countdown-token labels and highlight slices are structurally
  verified (module strings, ISO contents) but not visually confirmed —
  needs one VBox boot look. Same for Plymouth throbber/watermark
  placement and GRUB→Plymouth→GDM transition smoothness.
- GRUB layout assumes the 1024x768 canvas set in the ISO grub.cfg
  (`gfxpayload=keep` scales it); installed-system GRUB generation
  (installer phase) will need the same gfxmode to keep proportions.
- Plymouth font keys intentionally unset (stock fallback, as before);
  no custom GRUB pf2 font shipped (default font + ASCII text instead).
