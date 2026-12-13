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
CHROOT_DIR="${ROOT_DIR}/build/build-chroot"
SRC_DIR="${ROOT_DIR}/source/${PKG}"
WORK_DIR="/tmp/geniusros-build/${PKG}"
OUT_DIR="${ROOT_DIR}/build/packages/${PKG}"
LOG_FILE="${ROOT_DIR}/build/logs/build-${PKG}${REV:+-geniusros${REV}}.log"

if [[ ! -d "${CHROOT_DIR}" ]]; then
  echo "ERROR: Build chroot not found at ${CHROOT_DIR}. Run scripts/setup-build-env.sh first." >&2
  exit 1
fi
if [[ ! -d "${SRC_DIR}" ]]; then
  echo "ERROR: Source directory not found at ${SRC_DIR}." >&2
  exit 1
fi

mkdir -p "${OUT_DIR}" "${ROOT_DIR}/build/logs"

echo "=== Building ${PKG} ${REV:+(+geniusros${REV})} in isolated chroot ===" | tee "${LOG_FILE}"
START_TIME=$(date +%s)

sudo chroot "${CHROOT_DIR}" bash -c "
  set -euo pipefail
  apt-get update
  apt-get build-dep -y '${PKG}'
" 2>&1 | tee -a "${LOG_FILE}"

sudo rm -rf "${CHROOT_DIR}${WORK_DIR}"
sudo mkdir -p "${CHROOT_DIR}/tmp/geniusros-build"
sudo cp -a "${SRC_DIR}" "${CHROOT_DIR}${WORK_DIR}"

if [[ -n "${REV}" ]]; then
  sudo chroot "${CHROOT_DIR}" bash -c "
    set -euo pipefail
    cd '${WORK_DIR}'
    DEBEMAIL='builder@geniusros.local' DEBFULLNAME='GeniusROS Builder' \
      dch --local '+geniusros' --distribution resolute 'GeniusROS package revision +geniusros${REV}'
  " 2>&1 | tee -a "${LOG_FILE}"
fi

sudo chroot "${CHROOT_DIR}" bash -c "
  set -euo pipefail
  cd '${WORK_DIR}'
  DEB_BUILD_OPTIONS='parallel=2 nocheck' dpkg-buildpackage -us -uc -j2
" 2>&1 | tee -a "${LOG_FILE}"

sudo cp -v "${CHROOT_DIR}/tmp/geniusros-build/"*.{deb,ddeb,dsc,changes,buildinfo,tar.*} "${OUT_DIR}/" 2>/dev/null || true
sudo rm -rf "${CHROOT_DIR}${WORK_DIR}"

END_TIME=$(date +%s)
echo "=== Build finished in $((END_TIME - START_TIME))s ===" | tee -a "${LOG_FILE}"
ls -lh "${OUT_DIR}" | tee -a "${LOG_FILE}"
