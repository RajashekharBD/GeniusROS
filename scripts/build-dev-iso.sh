#!/usr/bin/env bash
set -euo pipefail

REUSE_SQUASHFS=false
COMP_ALGO="xz"
for arg in "$@"; do
  case "${arg}" in
    --reuse-squashfs) REUSE_SQUASHFS=true ;;
    --zstd) COMP_ALGO="zstd" ;;
    --xz) COMP_ALGO="xz" ;;
  esac
done

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
ISO_WORK="${ROOT_DIR}/build/iso-work"
SQUASHFS="${ISO_WORK}/casper/filesystem.squashfs"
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

"${ROOT_DIR}/scripts/validate-desktop-runtime.sh"

sudo -v
mkdir -p "${ROOT_DIR}/build/iso" "${ROOT_DIR}/build/logs"

if [[ "${REUSE_SQUASHFS}" == "true" ]]; then
  if [[ ! -s "${SQUASHFS}" ]]; then
    echo "ERROR: --reuse-squashfs specified, but ${SQUASHFS} is missing or empty." >&2
    exit 1
  fi
  echo "=== Validating existing SquashFS ===" | tee "${LOG_FILE}"
  unsquashfs -s "${SQUASHFS}" | tee -a "${LOG_FILE}"
else
  sudo rm -rf "${ISO_WORK}"
fi

mkdir -p "${ISO_WORK}"/{casper,boot/grub}
chmod 0755 "${ISO_WORK}" "${ISO_WORK}/casper" "${ISO_WORK}/boot" "${ISO_WORK}/boot/grub"

START_TIME=$(date +%s)
echo "=== Staging kernel, initramfs, and GRUB config ===" | tee -a "${LOG_FILE}"

sudo cp -L "${RUNTIME_ROOTFS}/boot/vmlinuz" "${ISO_WORK}/casper/vmlinuz"
sudo cp -L "${RUNTIME_ROOTFS}/boot/initrd.img" "${ISO_WORK}/casper/initrd"
sudo chown "$(id -u):$(id -g)" "${ISO_WORK}/casper/vmlinuz" "${ISO_WORK}/casper/initrd"
chmod 0644 "${ISO_WORK}/casper/vmlinuz" "${ISO_WORK}/casper/initrd"

if [[ "${REUSE_SQUASHFS}" == "false" ]]; then
  echo "=== Compressing SquashFS (comp=${COMP_ALGO}, mem=1500M, processors=2) ===" | tee -a "${LOG_FILE}"
  sudo mksquashfs "${RUNTIME_ROOTFS}" "${SQUASHFS}" \
    -comp "${COMP_ALGO}" -b 1M -mem 1500M -processors 2 \
    -e boot/vmlinuz* boot/initrd* 2>&1 | tee -a "${LOG_FILE}"
  sudo chown "$(id -u):$(id -g)" "${SQUASHFS}"
  chmod 0644 "${SQUASHFS}"
fi

if [[ -d "${ROOT_DIR}/packages/geniusros-branding/usr/share/grub/themes/geniusros" ]]; then
  mkdir -p "${ISO_WORK}/boot/grub/themes"
  cp -a "${ROOT_DIR}/packages/geniusros-branding/usr/share/grub/themes/geniusros" "${ISO_WORK}/boot/grub/themes/"
fi

cat <<'EOF' > "${ISO_WORK}/boot/grub/grub.cfg"
set default="0"
set timeout=5
insmod all_video
insmod gfxterm
insmod png
set gfxmode=1024x768
set gfxpayload=keep
terminal_output gfxterm
if [ -f /boot/grub/themes/geniusros/theme.txt ]; then
  set theme=/boot/grub/themes/geniusros/theme.txt
fi

menuentry "GeniusROS Live Session" {
    linux /casper/vmlinuz boot=casper quiet splash ---
    initrd /casper/initrd
}


menuentry "GeniusROS Safe Graphics" {
    linux /casper/vmlinuz boot=casper nomodeset ---
    initrd /casper/initrd
}
EOF
chmod 0644 "${ISO_WORK}/boot/grub/grub.cfg"

echo "=== Preflight dependency & readability checks ===" | tee -a "${LOG_FILE}"
for pkg in grub-pc-bin grub-efi-amd64-bin mtools xorriso; do
  if ! dpkg-query -W -f='${Status}' "${pkg}" 2>/dev/null | grep -q "install ok installed"; then
    echo "ERROR: Required host package missing: ${pkg}" | tee -a "${LOG_FILE}" >&2
    exit 1
  fi
done
for f in "${ISO_WORK}/casper/vmlinuz" "${ISO_WORK}/casper/initrd" "${SQUASHFS}" "${ISO_WORK}/boot/grub/grub.cfg"; do
  if [[ ! -r "${f}" || ! -s "${f}" ]]; then
    echo "ERROR: Required ISO file missing or unreadable: ${f}" | tee -a "${LOG_FILE}" >&2
    exit 1
  fi
  ls -lh "${f}" | tee -a "${LOG_FILE}"
done

echo "=== Generating bootable ISO (BIOS + UEFI) with grub-mkrescue ===" | tee -a "${LOG_FILE}"
grub-mkrescue -o "${ISO_OUT}" "${ISO_WORK}" -- -volid GENIUSROS_DEV 2>&1 | tee -a "${LOG_FILE}"

END_TIME=$(date +%s)
echo "=== ISO build finished in $((END_TIME - START_TIME))s ===" | tee -a "${LOG_FILE}"
ls -lh "${ISO_OUT}" "${SQUASHFS}" | tee -a "${LOG_FILE}"
df -h "${ROOT_DIR}" | tee -a "${LOG_FILE}"
