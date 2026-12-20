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
ISO_DIR="${ROOT_DIR}/build/iso"
ISO_OUT="${ISO_DIR}/GeniusROS-runtime-test-amd64.iso"
ISO_TMP="${ISO_DIR}/.GeniusROS-runtime-test-amd64.iso.tmp.$$"
LOG_DIR="${ROOT_DIR}/build/logs"
LOG_FILE="${LOG_DIR}/build-dev-iso.log"

# Output ownership target: the repository owner wins (stable even when
# invoked directly as root, e.g. wsl -u root, where SUDO_UID is unset and
# id -u would be 0 -> root-owned ISO that the dev user cannot replace).
TARGET_UID="$(stat -c '%u' "${ROOT_DIR}")"
TARGET_GID="$(stat -c '%g' "${ROOT_DIR}")"
if [[ "${TARGET_UID}" == "0" ]]; then
  TARGET_UID="${SUDO_UID:-$(id -u)}"
  TARGET_GID="${SUDO_GID:-$(id -g)}"
fi
TARGET_USER="$(id -un "${TARGET_UID}" 2>/dev/null || echo "${SUDO_USER:-$(id -un)}")"

cleanup_iso_tmp() {
  if [[ -e "${ISO_TMP}" ]]; then
    rm -f "${ISO_TMP}" || true
  fi
}
trap cleanup_iso_tmp EXIT INT TERM

if [[ ! -d "${RUNTIME_ROOTFS}" ]]; then
  echo "ERROR: ${RUNTIME_ROOTFS} not found. Run scripts/prepare-runtime-rootfs.sh first." >&2
  exit 1
fi

if mount | grep -q "${RUNTIME_ROOTFS}"; then
  echo "ERROR: Active mounts detected under ${RUNTIME_ROOTFS}. Unmount before building ISO." >&2
  exit 1
fi

mkdir -p "${ISO_DIR}" "${LOG_DIR}"

# Authenticate sudo up front and permanently repair output ownership
# (e.g. ISO left root-owned by a previous root invocation) instead of
# only erroring out in the preflight checks below.
sudo -v
sudo chown "${TARGET_UID}:${TARGET_GID}" "${ISO_DIR}" "${LOG_DIR}" 2>/dev/null || true
if [[ -e "${ISO_OUT}" ]]; then
  sudo chown "${TARGET_UID}:${TARGET_GID}" "${ISO_OUT}" 2>/dev/null || true
fi
if [[ -e "${LOG_FILE}" ]]; then
  sudo chown "${TARGET_UID}:${TARGET_GID}" "${LOG_FILE}" 2>/dev/null || true
fi

if [[ ! -w "${ISO_DIR}" ]]; then
  echo "ERROR: ISO output directory is not writable by $(id -un): ${ISO_DIR}" >&2
  echo "       Fix with: sudo chown ${TARGET_UID}:${TARGET_GID} \"${ISO_DIR}\"" >&2
  exit 1
fi

if [[ -e "${ISO_OUT}" ]]; then
  OUT_UID="$(stat -c '%u' "${ISO_OUT}")"
  if [[ "${OUT_UID}" != "${TARGET_UID}" || ! -w "${ISO_OUT}" ]]; then
    echo "ERROR: Existing ISO ${ISO_OUT} is owned by uid ${OUT_UID} or not writable (expected ${TARGET_USER}, uid ${TARGET_UID})." >&2
    echo "       grub-mkrescue/xorriso cannot safely replace a root-owned ISO; fix with:" >&2
    echo "       sudo chown ${TARGET_UID}:${TARGET_GID} \"${ISO_OUT}\"" >&2
    exit 1
  fi
fi

if [[ ! -w "${LOG_DIR}" ]] || [[ -e "${LOG_FILE}" && ! -w "${LOG_FILE}" ]]; then
  echo "ERROR: Build log path is not writable by $(id -un): ${LOG_FILE}" >&2
  echo "       Fix with: sudo chown ${TARGET_UID}:${TARGET_GID} \"${LOG_DIR}\" \"${LOG_FILE}\"" >&2
  exit 1
fi

"${ROOT_DIR}/scripts/validate-desktop-runtime.sh"

sudo -v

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
sudo chown "${TARGET_UID}:${TARGET_GID}" "${ISO_WORK}/casper/vmlinuz" "${ISO_WORK}/casper/initrd"
chmod 0644 "${ISO_WORK}/casper/vmlinuz" "${ISO_WORK}/casper/initrd"

if [[ "${REUSE_SQUASHFS}" == "false" ]]; then
  echo "=== Compressing SquashFS (comp=${COMP_ALGO}, mem=1500M, processors=2) ===" | tee -a "${LOG_FILE}"
  sudo mksquashfs "${RUNTIME_ROOTFS}" "${SQUASHFS}" \
    -comp "${COMP_ALGO}" -b 1M -mem 1500M -processors 2 2>&1 | tee -a "${LOG_FILE}"
  sudo chown "${TARGET_UID}:${TARGET_GID}" "${SQUASHFS}"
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
loadfont ($root)/boot/grub/themes/geniusros/ubuntu-14.pf2
loadfont ($root)/boot/grub/themes/geniusros/ubuntu-22.pf2
loadfont ($root)/boot/grub/themes/geniusros/ubuntu-bold-22.pf2
loadfont ($root)/boot/grub/themes/geniusros/ubuntu-bold-32.pf2
if [ -f /boot/grub/themes/geniusros/theme.txt ]; then
  set theme=/boot/grub/themes/geniusros/theme.txt
fi

menuentry "Try GeniusROS" {
    linux /casper/vmlinuz boot=casper quiet splash ---
    initrd /casper/initrd
}

menuentry "Install GeniusROS" {
    linux /casper/vmlinuz boot=casper geniusros.install=1 quiet splash ---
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

echo "=== Generating bootable ISO (BIOS + UEFI) to temporary file ===" | tee -a "${LOG_FILE}"
rm -f "${ISO_TMP}"
if ! grub-mkrescue -o "${ISO_TMP}" "${ISO_WORK}" -- -volid GENIUSROS_DEV 2>&1 | tee -a "${LOG_FILE}"; then
  echo "ERROR: grub-mkrescue failed; preserving existing ISO (if any): ${ISO_OUT}" | tee -a "${LOG_FILE}" >&2
  exit 1
fi

if [[ ! -s "${ISO_TMP}" ]]; then
  echo "ERROR: Generated temporary ISO is missing or empty: ${ISO_TMP}" | tee -a "${LOG_FILE}" >&2
  exit 1
fi

if [[ "$(stat -c '%u:%g' "${ISO_TMP}")" != "${TARGET_UID}:${TARGET_GID}" ]]; then
  chown "${TARGET_UID}:${TARGET_GID}" "${ISO_TMP}"
fi
chmod 0644 "${ISO_TMP}"

echo "=== Validating generated ISO before replacing ${ISO_OUT} ===" | tee -a "${LOG_FILE}"
if ! "${ROOT_DIR}/scripts/validate-dev-iso.sh" "${ISO_TMP}" 2>&1 | tee -a "${LOG_FILE}"; then
  echo "ERROR: New ISO failed validation; preserving existing ISO (if any): ${ISO_OUT}" | tee -a "${LOG_FILE}" >&2
  exit 1
fi

mv -f "${ISO_TMP}" "${ISO_OUT}"

END_TIME=$(date +%s)
echo "=== ISO build finished in $((END_TIME - START_TIME))s ===" | tee -a "${LOG_FILE}"
ls -lh "${ISO_OUT}" "${SQUASHFS}" | tee -a "${LOG_FILE}"
df -h "${ROOT_DIR}" | tee -a "${LOG_FILE}"
