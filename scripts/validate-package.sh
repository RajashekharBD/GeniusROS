#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <package-name>" >&2
  exit 1
fi

PKG="$1"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${ROOT_DIR}/build/packages/${PKG}"
LOG_FILE="${ROOT_DIR}/build/logs/validate-${PKG}.log"

if [[ ! -d "${OUT_DIR}" ]]; then
  echo "ERROR: Package output directory not found: ${OUT_DIR}" >&2
  exit 1
fi

{
  echo "=== Validating packages in ${OUT_DIR} ==="
  for deb in "${OUT_DIR}"/*.deb; do
    echo ""
    echo "--- Metadata: $(basename "${deb}") ---"
    dpkg-deb -I "${deb}"
    echo "--- File count: $(dpkg-deb -c "${deb}" | wc -l) ---"
  done

  echo ""
  echo "=== Lintian ==="
  lintian "${OUT_DIR}"/*.deb "${OUT_DIR}"/*.changes || true

  echo ""
  echo "=== SHA256 Checksums ==="
  (cd "${OUT_DIR}" && sha256sum *.deb *.dsc 2>/dev/null || sha256sum *.deb)
} | tee "${LOG_FILE}"
