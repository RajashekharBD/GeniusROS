#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO_OUT="${1:-${ROOT_DIR}/build/iso/GeniusROS-runtime-test-amd64.iso}"

if [[ ! -f "${ISO_OUT}" ]]; then
  echo "ERROR: ISO not found at ${ISO_OUT}" >&2
  exit 1
fi

echo "=== ISO Size ==="
ls -lh "${ISO_OUT}"

echo "=== ISO Volume & El Torito Boot Metadata ==="
EL_TORITO="$(xorriso -indev "${ISO_OUT}" -pvd_info -report_el_torito plain 2>&1)"
echo "${EL_TORITO}"

if ! echo "${EL_TORITO}" | grep -q "BIOS"; then
  echo "ERROR: BIOS El Torito boot entry missing!" >&2
  exit 1
fi
if ! echo "${EL_TORITO}" | grep -q "UEFI"; then
  echo "ERROR: UEFI El Torito boot entry missing!" >&2
  exit 1
fi
echo "OK: Both BIOS and UEFI El Torito boot entries verified."

echo "=== ISO9660 Contents ==="
xorriso -indev "${ISO_OUT}" -ls /casper /boot/grub 2>&1 || true

echo "=== SHA256 ==="
sha256sum "${ISO_OUT}"
