#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOTFS_DIR="${ROOT_DIR}/build/rootfs"
REPORT_FILE="${ROOT_DIR}/build/validate-rootfs.log"

if [[ ! -d "${ROOTFS_DIR}" ]]; then
  echo "ERROR: ${ROOTFS_DIR} does not exist." >&2
  exit 1
fi

{
  echo "=== 1. Ubuntu Release Identification ==="
  cat "${ROOTFS_DIR}/etc/os-release"

  echo ""
  echo "=== 2. CPU Architecture ==="
  sudo chroot "${ROOTFS_DIR}" dpkg --print-architecture

  echo ""
  echo "=== 3. Key Installed Package Versions ==="
  sudo chroot "${ROOTFS_DIR}" dpkg-query -W -f='${Package}\t${Version}\n' \
    linux-image-generic gnome-shell mutter-common gdm3 \
    gnome-shell-ubuntu-extensions gnome-control-center nautilus \
    network-manager pipewire wireplumber libgl1-mesa-dri apt dpkg

  echo ""
  echo "=== 4. Package Dependency Integrity (apt-get check) ==="
  sudo chroot "${ROOTFS_DIR}" apt-get check

  echo ""
  echo "=== 5. DPKG Audit ==="
  AUDIT_OUT="$(sudo chroot "${ROOTFS_DIR}" dpkg --audit 2>&1)"
  AUDIT_RC=$?
  echo "${AUDIT_OUT}"
  echo "dpkg --audit exit code: ${AUDIT_RC}"

  echo ""
  echo "=== 6. APT Repository Configuration ==="
  cat "${ROOTFS_DIR}/etc/apt/sources.list" 2>/dev/null || true
  ls -la "${ROOTFS_DIR}/etc/apt/sources.list.d/" 2>/dev/null || true

  echo ""
  echo "=== 7. GNOME Component Availability ==="
  for bin in gnome-shell gdm3 nautilus gnome-control-center pipewire NetworkManager; do
    if sudo chroot "${ROOTFS_DIR}" which "${bin}" >/dev/null 2>&1; then
      echo "OK: ${bin} -> $(sudo chroot "${ROOTFS_DIR}" which "${bin}")"
    else
      echo "MISSING: ${bin}"
      exit 1
    fi
  done

  echo ""
  echo "=== 8. Root Filesystem Size ==="
  sudo du -sh "${ROOTFS_DIR}"

  echo ""
  echo "=== 9. Remaining Host Storage ==="
  df -h "${ROOT_DIR}"

  echo ""
  echo "=== 10. Mount Cleanup Check ==="
  mount | grep "${ROOTFS_DIR}" || echo "OK: No leftover mounts under ${ROOTFS_DIR}"
} | tee "${REPORT_FILE}"
