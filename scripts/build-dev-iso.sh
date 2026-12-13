#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
ISO_WORK="${ROOT_DIR}/build/iso-work"
ISO_OUT="${ROOT_DIR}/build/iso/GeniusROS-runtime-test-amd64.iso"
LOG_FILE="${ROOT_DIR}/build/logs/build-dev-iso.log"

if [[ ! -d "${RUNTIME_ROOTFS}" ]]; then
  echo "ERROR: ${RUNTIME_ROOTFS} not found. Run scripts/prepare-runtime-rootfs.sh first." >&2
  exit 1
fi

if mount | grep -q "${RUNTIME_ROOTFS}"; then
  echo "ERROR: Active mounts detected under ${RUNTIME_ROOTFS}. Unmount before building ISO." >&2
  exit 1
fi

sudo -v
mkdir -p "${ROOT_DIR}/build/iso" "${ROOT_DIR}/build/logs"
sudo rm -rf "${ISO_WORK}"
mkdir -p "${ISO_WORK}"/{casper,boot/grub}

START_TIME=$(date +%s)
echo "=== Building temporary development ISO ===" | tee "${LOG_FILE}"

sudo cp -L "${RUNTIME_ROOTFS}/boot/vmlinuz" "${ISO_WORK}/casper/vmlinuz"
sudo cp -L "${RUNTIME_ROOTFS}/boot/initrd.img" "${ISO_WORK}/casper/initrd"

echo "=== Compressing SquashFS (mem=1500M, processors=2) ===" | tee -a "${LOG_FILE}"
sudo mksquashfs "${RUNTIME_ROOTFS}" "${ISO_WORK}/casper/filesystem.squashfs" \
  -comp xz -b 1M -mem 1500M -processors 2 \
  -e boot/vmlinuz* boot/initrd* 2>&1 | tee -a "${LOG_FILE}"

cat <<'EOF' > "${ISO_WORK}/boot/grub/grub.cfg"
set default="0"
set timeout=5

menuentry "GeniusROS Runtime Test (Live Session)" {
    linux /casper/vmlinuz boot=casper quiet splash ---
    initrd /casper/initrd
}

menuentry "GeniusROS Runtime Test (Safe Graphics)" {
    linux /casper/vmlinuz boot=casper nomodeset ---
    initrd /casper/initrd
}
EOF

echo "=== Generating bootable ISO with grub-mkrescue ===" | tee -a "${LOG_FILE}"
grub-mkrescue -o "${ISO_OUT}" "${ISO_WORK}" 2>&1 | tee -a "${LOG_FILE}"

END_TIME=$(date +%s)
echo "=== ISO build finished in $((END_TIME - START_TIME))s ===" | tee -a "${LOG_FILE}"
ls -lh "${ISO_OUT}" "${ISO_WORK}/casper/filesystem.squashfs" | tee -a "${LOG_FILE}"
df -h "${ROOT_DIR}" | tee -a "${LOG_FILE}"
