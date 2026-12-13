#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
LOG_FILE="${ROOT_DIR}/build/logs/fix-runtime-desktop.log"
LOCK_FILE="${ROOT_DIR}/build/build.lock"

if [[ ! -d "${RUNTIME_ROOTFS}" ]]; then
  echo "ERROR: ${RUNTIME_ROOTFS} not found." >&2
  exit 1
fi

mkdir -p "${ROOT_DIR}/build/logs"

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another build is running." >&2
  exit 1
fi

sudo -v

cleanup_mounts() {
  for m in dev/pts dev proc sys; do
    if mountpoint -q "${RUNTIME_ROOTFS}/${m}" 2>/dev/null; then
      sudo umount -lf "${RUNTIME_ROOTFS}/${m}" || true
    fi
  done
}
trap cleanup_mounts EXIT INT TERM

sudo mount --bind /dev "${RUNTIME_ROOTFS}/dev"
sudo mount -t devpts devpts "${RUNTIME_ROOTFS}/dev/pts" -o gid=5,mode=620
sudo mount -t proc proc "${RUNTIME_ROOTFS}/proc"
sudo mount -t sysfs sysfs "${RUNTIME_ROOTFS}/sys"

echo "=== Installing missing GNOME, Casper, Plymouth, and Fingerprint packages ===" | tee "${LOG_FILE}"
sudo chroot "${RUNTIME_ROOTFS}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "
    set -euo pipefail
    apt-get update
    apt-get install -y \
      gnome-menus gir1.2-gmenu-3.0 \
      yaru-theme-gtk yaru-theme-icon \
      plymouth-label kbd console-setup \
      fprintd libpam-fprintd
    mkdir -p /var/crash
    chmod 1777 /var/crash
    glib-compile-schemas /usr/share/glib-2.0/schemas/
    update-initramfs -u -k all
    apt-get check
    dpkg --audit
  " </dev/null 2>&1 | tee -a "${LOG_FILE}"

cleanup_mounts
echo "=== Desktop & Casper runtime fix complete ===" | tee -a "${LOG_FILE}"
