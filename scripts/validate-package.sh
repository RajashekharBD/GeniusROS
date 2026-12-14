#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <package-name> [--geniusros-rev <N>]" >&2
  exit 1
fi

PKG="$1"
REV=""
if [[ "${2:-}" == "--geniusros-rev" && -n "${3:-}" ]]; then
  REV="$3"
fi
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${ROOT_DIR}/build/packages/${PKG}"
LOG_FILE="${ROOT_DIR}/build/logs/validate-${PKG}${REV:+-geniusros${REV}}.log"

if [[ ! -d "${OUT_DIR}" ]]; then
  echo "ERROR: Package output directory not found: ${OUT_DIR}" >&2
  exit 1
fi

shopt -s nullglob
if [[ -n "${REV}" ]]; then
  DEBS=("${OUT_DIR}/${PKG}"*"+geniusros${REV}"*.deb)
else
  DEBS=("${OUT_DIR}/${PKG}"_*.deb "${OUT_DIR}/${PKG}"-*.deb)
fi
shopt -u nullglob

if [[ ${#DEBS[@]} -eq 0 ]]; then
  echo "ERROR: No .deb packages found in ${OUT_DIR}. Build may have failed." >&2
  exit 1
fi

{
  echo "=== Validating ${#DEBS[@]} package(s) in ${OUT_DIR} ==="
  for deb in "${DEBS[@]}"; do
    echo ""
    echo "--- Metadata: $(basename "${deb}") ---"
    dpkg-deb -I "${deb}"
    echo "--- File count: $(dpkg-deb -c "${deb}" | wc -l) ---"
  done

  echo ""
  echo "=== Lintian ==="
  lintian "${DEBS[@]}" || true

  echo ""
  echo "=== SHA256 Checksums ==="
  (cd "${OUT_DIR}" && sha256sum *.deb *.dsc 2>/dev/null || sha256sum *.deb)
} | tee "${LOG_FILE}"
