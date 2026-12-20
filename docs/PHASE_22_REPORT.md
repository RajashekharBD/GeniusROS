# Phase 22 — System-wide Customization & Optimization Report

**Checkpoint:** `0fd2bf0` (`geniusros-branding 0.1.40-dev`, Phase 21 baseline `b3ef9be` preserved)

## 1. Subphases Implemented
- **Phase 22.1 (`5f72ee9`) — GeniusROS Signature & Appearance Presets:**
  - Updated [99_geniusros-branding.gschema.override](file:///home/rajas/GeniusROS/packages/geniusros-branding/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override) with native Mutter & WM defaults (`edge-tiling=true`, `dynamic-workspaces=true`, `workspaces-only-on-primary=true`, `attach-modal-dialogs=true`, `center-new-windows=true`, `button-layout='close,minimize,maximize:'`, `clock-show-weekday=true`, `show-battery-percentage=true`, `enable-animations=true`).
  - Added [geniusros-preset](file:///home/rajas/GeniusROS/packages/geniusros-branding/usr/local/bin/geniusros-preset) supporting `signature` (default), `windows`, and `minimal` presets via native `gsettings`.
- **Phase 22.2 (`c13e8bf`) — Boot Critical-Path Optimization:**
  - Added [geniusros-guard.conf](file:///home/rajas/GeniusROS/packages/geniusros-branding/etc/systemd/system/casper-md5check.service.d/geniusros-guard.conf) (`ConditionKernelCommandLine=boot=casper` + `ConditionPathExists=/cdrom/md5sum.txt`).
  - Added [geniusros-timeout.conf](file:///home/rajas/GeniusROS/packages/geniusros-branding/etc/systemd/system/NetworkManager-wait-online.service.d/geniusros-timeout.conf) (`NM_ONLINE_TIMEOUT=10`).
- **Phase 22.3 (`583bcbd`–`0fd2bf0`) — Offline Updates, GRUB Persistence, Cleanup & Shutdown Polish:**
  - **Plymouth Offline Updates (`0.1.34-dev`):** Separated `geniusros.plymouth` coordinates (`WatermarkVerticalAlignment=.28`, `TitleVerticalAlignment=.52`, `VerticalAlignment=.68`, `MessageBelowAnimation=true`) and isolated `packagekit-offline-update.service` / `packagekit.service` output to `journald` with `DEBIAN_FRONTEND=noninteractive`.
  - **Installed-System GRUB Persistence (`0.1.35-dev`):** Added `/etc/default/grub.d/99-geniusros.cfg` (`GRUB_THEME`, `GRUB_GFXMODE="auto"`, `GRUB_GFXPAYLOAD_LINUX="keep"`, `GRUB_TERMINAL_OUTPUT="gfxterm"`, `GRUB_TIMEOUT_STYLE="menu"`, `GRUB_TIMEOUT="5"`) and `postinst` sync to `/boot/grub/themes/geniusros/` + `update-grub`.
  - **Calamares Cleanup & Error Detection (`0.1.37-dev`):** Replaced `packages.conf` (`autoremove`) with `shellprocess@cleanup` (`apt-get --purge -q -y remove calamares calamares-data libcalamares3.3 libcalamaresui3.3 casper` + `apt-mark manual` for core deps) and removed `|| true` from `update-grub` / `update-initramfs -u` in `postinst`.
  - **systemd 259.9 Audit (`0.1.38-dev`):** Removed obsolete `DefaultCPUAccounting=yes` from `90-geniusros-resources.conf`.
  - **Completion & Shutdown (`0.1.39-dev`–`0.1.40-dev`):** Added Calamares `finished.conf` (`restartNowMode: "user-checked"`) preserving Casper's `casper-stop` media-removal prompt; resized GRUB `logo.png` to `88×88`, reduced selection highlight (`item_height = 44`), set `font = "Ubuntu Regular 14"` + `height = 3` on `progress_bar`, and added `SuppressMessages=true` + `/usr/lib/systemd/system-shutdown/geniusros-plymouth-black` for a clean splash-to-black shutdown transition.

## 2. Verification Results

### Static & Local Checks (`PASS`)
- `bash scripts/build-branding.sh` (`geniusros-branding_0.1.40-dev_all.deb`): `PASS`
- `./scripts/test-system-lifecycle.sh`: `PASS` (`PASS=20 FAIL=0`)
- `glib-compile-schemas --strict` & `bash -n` on `geniusros-preset`: `PASS`
- `systemd-analyze --root=build/runtime-rootfs verify default.target`: `PASS` (offline graph check)
- GRUB `theme.txt` bounding-box check (`640×480` to `1920×1080`): `PASS` (`overlaps=NONE`)
- APT purge simulation (`calamares`, `calamares-data`, `libcalamares3.3`, `libcalamaresui3.3`, `casper`): `PASS` (core deps preserved when `autoremove` is avoided)

### Runtime Checks (`PASS` in VirtualBox on installed VM)
- Installed-system graphical GRUB theme persistence across offline updates: `PASS`
- Plymouth graphical offline-update progress without overlapping console output: `PASS`
- Offline update completion, automatic reboot, desktop return, and App Center *Up to Date*: `PASS`

### Outstanding Validation (Carried into Phase 24) & Unresolved Issues
- Consolidated Phase 22 ISO build (`./scripts/build-runtime-update.sh`): `BLOCKED` (requires interactive `sudo`)
- Multi-resolution GRUB visual rendering (`640×480`–`1920×1080`), Calamares `shellprocess@cleanup` / `finished.conf` / `casper-stop` prompt, and clean shutdown black transition on consolidated ISO: `NOT TESTED` (carried into Phase 24)
- **Unresolved Kernel Stability Issue:** 69s soft lockup (`swapper/1:0` at `pv_native_safe_halt+0xb/0x10`, `raid6_pq(+)`) and `rcu_preempt` stall observed on stock `7.0.0-48-generic #48-Ubuntu PREEMPT(lazy)` under VirtualBox 7.2.22 Hyper-V NEM (`GIM Provider="KVM"`, 4 vCPUs); pending comparative stock Ubuntu 26.04 VM test (Phase 24) and physical hardware validation (Phase 25).
