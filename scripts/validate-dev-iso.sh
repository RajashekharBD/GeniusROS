#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO_OUT="${ROOT_DIR}/build/iso/GeniusROS-runtime-test-amd64.iso"

if [[ ! -f "${ISO_OUT}" ]]; then
  echo "ERROR: ISO not found at ${ISO_OUT}" >&2
  exit 1
fi

echo "=== ISO Size ==="
ls -lh "${ISO_OUT}"

echo "=== ISO9660 Contents ==="
xorriso -indev "${ISO_OUT}" -ls /casper /boot/grub 2>&1 || true

echo "=== SHA256 ==="
sha256sum "${ISO_OUT}"
