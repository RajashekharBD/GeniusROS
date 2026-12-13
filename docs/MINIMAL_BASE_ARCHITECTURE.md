# Minimal Base Architecture

GeniusROS builds a minimal, package-based Ubuntu 26.04 LTS (`resolute`) rootfs using `mmdebstrap` (`--variant=minbase`) and layered package groups:

1. **Core OS Layer:** `base-files`, `systemd`, `systemd-sysv`, `apt`, `dpkg`, `ubuntu-keyring`, `ca-certificates`.
2. **Kernel & Boot Layer:** `linux-image-generic`, `linux-firmware`, `intel-microcode`, `amd64-microcode`, `grub-efi-amd64-signed`, `grub-pc-bin`, `shim-signed`, `plymouth`, `casper`.
3. **Display & Desktop Layer:** `gdm3`, `gnome-shell`, `mutter-common`, `gnome-shell-ubuntu-extensions` (`+geniusros1`), `gnome-control-center`, `nautilus`, `xdg-desktop-portal-gnome`, `xwayland`.
4. **Audio, Network & Hardware Layer:** `pipewire`, `wireplumber`, `pipewire-pulse`, `network-manager`, `wpasupplicant`, `bluez`, `power-profiles-daemon`, `upower`, `fwupd`.
5. **Installer & Recovery Layer:** Selected installer (`calamares` or `ubuntu-desktop-bootstrap` — see `INSTALLER_EVALUATION.md`), `os-prober`, `cryptsetup`, `lvm2`, `btrfs-progs`, `dosfstools`.
