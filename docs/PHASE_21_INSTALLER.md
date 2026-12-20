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

## 3. Validation Status & Closure
- **Verified (`PASS`):**
  - Calamares `3.3.14` completed all installation stages (`Erase disk`, `No swap`, `ext4` root + 512 MiB EFI, `unpackfs`, `initramfs`, `users`, `grubcfg`, `bootloader`, `umount`) onto a disposable 25 GiB VirtualBox VDI.
  - With the ISO removed (`[Optical Drive] Empty`), the installed system booted independently to the GeniusROS desktop with no live Welcome screen or installer autostart.
- **Note:** Signature GRUB radial-gradient theme (`0.1.32-dev`) will be visually verified in the next consolidated ISO build (Phase 22).
