# Phase 21 — GeniusROS Installer Architecture & Decisions

## 1. Installer Selection & Reference Comparison
- **Selected:** **Calamares** (`3.3.14-0ubuntu25.26.04.1` in Ubuntu `resolute` `universe`).
- **Comparison:**
  - **Ubuntu Desktop Bootstrap / Subiquity:** Tightly coupled to `snapd`/Flutter bootstrap; harder to brand cleanly without forking.
  - **Pop!_OS / elementary OS:** Custom Rust/Vala installers tied to their own ecosystems.
  - **CachyOS / Bazzite / Lubuntu / Kubuntu:** **Calamares** with declarative `settings.conf`, `partition.conf`, `unpackfs.conf`, `bootloader.conf`, and `branding.desc`.

## 2. Capabilities & Phase 23 Recovery Compatibility
- **Live-desktop launch:** `Install GeniusROS` (`/usr/local/share/applications/install-geniusros.desktop`, `Exec=pkexec calamares`, `TryExec=calamares`).
- **Partitioning & Dual-Boot:** Guided erase-disk (with explicit confirmation), manual partitioning, `os-prober` dual-boot detection, optional LUKS encryption (`enableLuksAutomatedPartitioning: true`), 512 MiB `/boot/efi` (UEFI) + legacy BIOS (`grub-pc-bin`).
- **Phase 23 Snapshot/Rollback Readiness:** Supports `ext4` (default) and `btrfs` (`btrfs-progs` already in manifest) with standard `/boot/efi` + `/` layout so Phase 23 `grubenv` failed-boot counter and `apt` snapshot/restore points require no repartitioning.
- **Preserved Configurations:** `unpackfs` copies `/cdrom/casper/filesystem.squashfs` directly, preserving GNOME desktop customizations, Brave, App Center, AppArmor profiles, Netplan, ZRAM, `systemd-oomd`, THP, and GameMode.

## 3. Validation Status & Limitations
- **Verified:** `geniusros-branding_0.1.19-dev_all.deb` built and verified (`dpkg-deb -c`); `calamares 3.3.14-0ubuntu25.26.04.1` verified available in `resolute`.
- **Pending (Disposable VirtualBox VM):** End-to-end disk partitioning, LUKS encryption, dual-boot, and installed-system first-boot/update verification must be executed in a disposable VirtualBox VM after installing `calamares` + `geniusros-branding=0.1.19-dev` via `./scripts/build-runtime-update.sh calamares`.
