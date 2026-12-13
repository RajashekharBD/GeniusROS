#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROOT_DIR="${ROOT_DIR}/build/build-chroot"
LOCK_FILE="${ROOT_DIR}/build/build.lock"

if [[ ! -d "${CHROOT_DIR}" ]]; then
  echo "ERROR: Build chroot not found at ${CHROOT_DIR}." >&2
  exit 1
fi

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another build or repair process is currently running." >&2
  exit 1
fi

cleanup_mounts() {
  for m in dev/pts dev proc sys; do
    if mountpoint -q "${CHROOT_DIR}/${m}" 2>/dev/null; then
      sudo umount -lf "${CHROOT_DIR}/${m}" || true
    fi
  done
}
trap cleanup_mounts EXIT

echo "=== Checking for active apt/dpkg processes ==="
if pgrep -x "apt-get|apt|dpkg" >/dev/null 2>&1; then
  echo "WARNING: Active apt/dpkg processes detected on host; verify none are inside ${CHROOT_DIR}."
fi

echo "=== Mounting /dev, /dev/pts, /proc, /sys into ${CHROOT_DIR} ==="
sudo mount --bind /dev "${CHROOT_DIR}/dev"
sudo mount -t devpts devpts "${CHROOT_DIR}/dev/pts" -o gid=5,mode=620
sudo mount -t proc proc "${CHROOT_DIR}/proc"
sudo mount -t sysfs sysfs "${CHROOT_DIR}/sys"

echo "=== Repairing interrupted package transactions ==="
sudo chroot "${CHROOT_DIR}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "
    set -euo pipefail
    dpkg --configure -a
    apt-get -f install -y
    dpkg --audit
    apt-get check
  "

echo "=== Build chroot repaired and verified ==="
