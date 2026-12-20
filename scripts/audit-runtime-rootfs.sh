#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
DPKG_ADMIN="${RUNTIME_ROOTFS}/var/lib/dpkg"

FAIL_COUNT=0
WARN_COUNT=0
PASS_COUNT=0

check_pkg() {
  local pkg="$1"
  local level="${2:-FAIL}"
  if dpkg-query --admindir="${DPKG_ADMIN}" -W -f='${Status}' "${pkg}" 2>/dev/null | grep -q "install ok installed"; then
    echo "[PASS] Package installed: ${pkg}"
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    echo "[${level}] Package missing: ${pkg}"
    if [[ "${level}" == "FAIL" ]]; then
      FAIL_COUNT=$((FAIL_COUNT + 1))
    else
      WARN_COUNT=$((WARN_COUNT + 1))
    fi
  fi
}

check_path() {
  local p="$1"
  local desc="$2"
  local level="${3:-FAIL}"
  if [[ -e "${RUNTIME_ROOTFS}${p}" ]]; then
    echo "[PASS] ${desc}: ${p}"
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    echo "[${level}] Missing ${desc}: ${p}"
    if [[ "${level}" == "FAIL" ]]; then
      FAIL_COUNT=$((FAIL_COUNT + 1))
    else
      WARN_COUNT=$((WARN_COUNT + 1))
    fi
  fi
}

if [[ ! -d "${RUNTIME_ROOTFS}" ]]; then
  echo "[FAIL] Runtime rootfs not found: ${RUNTIME_ROOTFS}"
  exit 1
fi

echo "=== GeniusROS Runtime Rootfs Audit ==="
for pkg in gnome-shell gnome-shell-common gnome-shell-ubuntu-extensions ubuntu-session \
           gnome-session-bin gnome-settings-daemon gdm3 nautilus gnome-control-center \
           gnome-menus gir1.2-gmenu-3.0 yaru-theme-gnome-shell yaru-theme-gtk yaru-theme-icon \
           dbus-user-session polkitd pkexec network-manager pipewire wireplumber \
           casper plymouth plymouth-label kbd console-setup apparmor calamares efibootmgr rsync geniusros-branding; do
  check_pkg "${pkg}" "FAIL"
done

for pkg in fprintd libpam-fprintd bluez upower power-profiles-daemon \
           iputils-ping systemd-oomd systemd-zram-generator gamemode \
           gnome-software gnome-software-plugin-deb gnome-software-plugin-snap \
           packagekit appstream snapd; do
  check_pkg "${pkg}" "WARNING"
done

check_path "/usr/share/wayland-sessions/ubuntu.desktop" "Ubuntu Wayland session" "FAIL"
check_path "/usr/share/gnome-shell/modes/ubuntu.json" "Ubuntu Shell mode" "FAIL"
check_path "/usr/share/gnome-shell/extensions/ubuntu-dock@ubuntu.com" "Ubuntu Dock extension" "FAIL"
check_path "/usr/share/glib-2.0/schemas/gschemas.compiled" "Compiled GSettings schemas" "FAIL"
check_path "/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override" "GeniusROS GSettings override" "FAIL"
check_path "/etc/os-release" "OS release identity" "FAIL"
check_path "/etc/netplan/01-network-manager-all.yaml" "Netplan NetworkManager renderer" "FAIL"
check_path "/etc/apparmor.d/unprivileged_userns" "AppArmor unprivileged_userns profile" "FAIL"
check_path "/etc/apparmor.d/bwrap-userns-restrict" "AppArmor bwrap profile" "FAIL"
check_path "/etc/apparmor.d/brave" "AppArmor Brave profile" "FAIL"
check_path "/etc/systemd/system/apparmor.service.d/geniusros-live-load.conf" "AppArmor live-boot load override" "FAIL"
check_path "/usr/local/share/applications/org.gnome.Software.desktop" "GeniusROS App Center desktop entry" "FAIL"
check_path "/etc/calamares/settings.conf" "Calamares installer configuration" "FAIL"
check_path "/etc/calamares/modules/mount.conf" "Calamares mount configuration" "FAIL"
check_path "/usr/local/share/applications/install-geniusros.desktop" "Install GeniusROS desktop entry" "FAIL"
check_path "/usr/local/bin/geniusros-welcome" "GeniusROS Welcome executable" "FAIL"
check_path "/usr/local/bin/geniusros-preset" "GeniusROS appearance preset tool" "FAIL"
check_path "/etc/xdg/autostart/geniusros-welcome.desktop" "GeniusROS Welcome autostart" "FAIL"
check_path "/usr/share/backgrounds/geniusros/geniusros-wallpaper-dark.svg" "GeniusROS dark wallpaper" "FAIL"
check_path "/usr/share/backgrounds/geniusros/geniusros-wallpaper-light.svg" "GeniusROS light wallpaper" "FAIL"
check_path "/usr/share/pixmaps/geniusros-logo.svg" "GeniusROS logo" "FAIL"
check_path "/usr/share/grub/themes/geniusros/theme.txt" "GeniusROS GRUB theme" "FAIL"
check_path "/usr/share/plymouth/themes/geniusros/geniusros.plymouth" "GeniusROS Plymouth theme" "FAIL"
check_path "/boot/vmlinuz" "Kernel image" "FAIL"
check_path "/boot/initrd.img" "Initramfs image" "FAIL"
check_path "/var/crash" "Crash directory" "WARNING"

echo ""
echo "=== Summary: PASS=${PASS_COUNT} WARNING=${WARN_COUNT} FAIL=${FAIL_COUNT} ==="
if [[ ${FAIL_COUNT} -gt 0 ]]; then
  exit 1
fi
