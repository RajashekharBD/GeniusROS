#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
LOG_FILE="${ROOT_DIR}/build/logs/fix-runtime-session.log"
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

echo "=== Installing ubuntu-session and regenerating initramfs ===" | tee "${LOG_FILE}"
sudo chroot "${RUNTIME_ROOTFS}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "
    set -euo pipefail
    apt-get update
    apt-get install -y --no-install-recommends ubuntu-session
    update-initramfs -u -k all
    apt-get check
    dpkg --audit
    ls -la /usr/share/wayland-sessions/
    ls -la /usr/share/gnome-session/sessions/
    dpkg-query -W gnome-shell gnome-shell-ubuntu-extensions ubuntu-session
  " </dev/null 2>&1 | tee -a "${LOG_FILE}"

cleanup_mounts
echo "=== Session fix complete ===" | tee -a "${LOG_FILE}"
