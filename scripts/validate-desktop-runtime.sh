#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
echo "=== Running Preflight Desktop Runtime Validation ==="
"${ROOT_DIR}/scripts/audit-runtime-rootfs.sh"
echo "=== Preflight Desktop Runtime Validation PASSED ==="
