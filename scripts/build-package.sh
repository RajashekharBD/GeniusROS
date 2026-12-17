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
UPSTREAM_DIR="${ROOT_DIR}/upstream"
CHECKSUM_FILE="${ROOT_DIR}/manifests/source-checksums.sha256"
SRC_DIR="${ROOT_DIR}/source/${PKG}"
WORK_PARENT="/tmp/geniusros-build-${PKG}"
WORK_DIR="${WORK_PARENT}/${PKG}"
OUT_DIR="${ROOT_DIR}/build/packages/${PKG}"
LOG_FILE="${ROOT_DIR}/build/logs/build-${PKG}${REV:+-geniusros${REV}}.log"
LOCK_FILE="${ROOT_DIR}/build/build.lock"

if [[ ! -d "${CHROOT_DIR}" ]]; then
  echo "ERROR: Build chroot not found at ${CHROOT_DIR}. Run scripts/setup-build-env.sh first." >&2
  exit 1
fi
if [[ ! -d "${SRC_DIR}" ]]; then
  echo "ERROR: Source directory not found at ${SRC_DIR}." >&2
  exit 1
fi

mkdir -p "${OUT_DIR}" "${ROOT_DIR}/build/logs"

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another build is already running (lock: ${LOCK_FILE})." >&2
  exit 1
fi

# Authenticate sudo upfront so subsequent </dev/null commands never suspend on PTY
sudo -v

cleanup_mounts() {
  for m in dev/pts dev proc sys; do
    if mountpoint -q "${CHROOT_DIR}/${m}" 2>/dev/null; then
      sudo umount -lf "${CHROOT_DIR}/${m}" || true
    fi
  done
}
trap cleanup_mounts EXIT

echo "=== Building ${PKG} ${REV:+(+geniusros${REV})} in isolated chroot ===" | tee "${LOG_FILE}"
START_TIME=$(date +%s)

sudo mount --bind /dev "${CHROOT_DIR}/dev"
sudo mount -t devpts devpts "${CHROOT_DIR}/dev/pts" -o gid=5,mode=620
sudo mount -t proc proc "${CHROOT_DIR}/proc"
sudo mount -t sysfs sysfs "${CHROOT_DIR}/sys"

sudo chroot "${CHROOT_DIR}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "
    set -euo pipefail
    apt-get update
    apt-get build-dep -y '${PKG}'
  " </dev/null 2>&1 | tee -a "${LOG_FILE}"

sudo rm -rf "${CHROOT_DIR}${WORK_PARENT}"
sudo mkdir -p "${CHROOT_DIR}${WORK_PARENT}"
sudo cp -a "${SRC_DIR}" "${CHROOT_DIR}${WORK_DIR}"

SOURCE_FORMAT="3.0 (native)"
if [[ -f "${SRC_DIR}/debian/source/format" ]]; then
  SOURCE_FORMAT="$(cat "${SRC_DIR}/debian/source/format")"
fi
echo "Detected Debian source format: ${SOURCE_FORMAT}" | tee -a "${LOG_FILE}"

if [[ "${SOURCE_FORMAT}" == *"quilt"* ]]; then
  shopt -s nullglob
  ORIG_TARBALLS=("${UPSTREAM_DIR}/${PKG}_"*.orig*.tar.*)
  shopt -u nullglob
  if [[ ${#ORIG_TARBALLS[@]} -eq 0 ]]; then
    echo "ERROR: 3.0 (quilt) format requires orig tarball(s) in ${UPSTREAM_DIR}/" | tee -a "${LOG_FILE}" >&2
    exit 1
  fi
  for tb in "${ORIG_TARBALLS[@]}"; do
    tb_base="$(basename "${tb}")"
    if [[ -f "${CHECKSUM_FILE}" ]]; then
      (cd "${UPSTREAM_DIR}" && grep -F " ${tb_base}" "${CHECKSUM_FILE}" | sha256sum -c -) | tee -a "${LOG_FILE}"
    fi
    sudo cp -a "${tb}" "${CHROOT_DIR}${WORK_PARENT}/${tb_base}"
  done
fi

PATCH_DIR="${ROOT_DIR}/patches/${PKG}"
if [[ -d "${PATCH_DIR}" ]]; then
  # Deterministic order: <patch-dir>/order.txt (when present) is the
  # single source of truth shared with the MDK harness; otherwise glob.
  GENIUS_PATCHES=()
  if [[ -f "${PATCH_DIR}/order.txt" ]]; then
    while IFS= read -r patch_name; do
      [[ -z "${patch_name}" || "${patch_name}" == \#* ]] && continue
      GENIUS_PATCHES+=("${PATCH_DIR}/${patch_name}")
    done < "${PATCH_DIR}/order.txt"
    echo "Using explicit patch order from ${PATCH_DIR}/order.txt (${#GENIUS_PATCHES[@]} patches)" | tee -a "${LOG_FILE}"
  else
    shopt -s nullglob
    GENIUS_PATCHES=("${PATCH_DIR}"/*.patch)
    shopt -u nullglob
  fi
  if [[ ${#GENIUS_PATCHES[@]} -gt 0 ]]; then
    if [[ "${SOURCE_FORMAT}" == *"quilt"* ]]; then
      sudo mkdir -p "${CHROOT_DIR}${WORK_DIR}/debian/patches"
      sudo touch "${CHROOT_DIR}${WORK_DIR}/debian/patches/series"
      for p in "${GENIUS_PATCHES[@]}"; do
        p_base="$(basename "${p}")"
        echo "Integrating quilt patch: ${p_base}" | tee -a "${LOG_FILE}"
        sudo cp -a "${p}" "${CHROOT_DIR}${WORK_DIR}/debian/patches/${p_base}"
        if ! sudo grep -qxF "${p_base}" "${CHROOT_DIR}${WORK_DIR}/debian/patches/series"; then
          echo "${p_base}" | sudo tee -a "${CHROOT_DIR}${WORK_DIR}/debian/patches/series" >/dev/null
        fi
      done
    else
      for p in "${GENIUS_PATCHES[@]}"; do
        p_base="$(basename "${p}")"
        echo "Applying native patch (zero fuzz): ${p_base}" | tee -a "${LOG_FILE}"
        sudo patch -p1 --fuzz=0 -d "${CHROOT_DIR}${WORK_DIR}" < "${p}" | tee -a "${LOG_FILE}"
      done
    fi
  fi
fi

if [[ -n "${REV}" ]]; then
  sudo chroot "${CHROOT_DIR}" env \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    DEBIAN_FRONTEND=noninteractive \
    bash -c "
      set -euo pipefail
      cd '${WORK_DIR}'
      BASE_VER=\$(dpkg-parsechangelog -S Version | sed 's/+geniusros[0-9]*\$//')
      DEBEMAIL='maintainers@geniusros.org' DEBFULLNAME='GeniusROS Maintainers' \
        dch --newversion \"\${BASE_VER}+geniusros${REV}\" --distribution resolute 'GeniusROS package revision +geniusros${REV}'
    " </dev/null 2>&1 | tee -a "${LOG_FILE}"
fi

sudo chroot "${CHROOT_DIR}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "
    set -euo pipefail
    cd '${WORK_DIR}'
    DEB_BUILD_OPTIONS='parallel=2 nocheck' dpkg-buildpackage -us -uc -j2
  " </dev/null 2>&1 | tee -a "${LOG_FILE}"

sudo cp -v "${CHROOT_DIR}${WORK_PARENT}/"*.{deb,ddeb,dsc,changes,buildinfo,tar.*} "${OUT_DIR}/" 2>/dev/null || true
sudo rm -rf "${CHROOT_DIR}${WORK_PARENT}"

if [[ -n "${REV}" ]]; then
  shopt -s nullglob
  REV_DEBS=("${OUT_DIR}"/*"+geniusros${REV}"*.deb)
  shopt -u nullglob
  if [[ ${#REV_DEBS[@]} -eq 0 ]]; then
    echo "ERROR: Expected +geniusros${REV} .deb package(s) were not generated in ${OUT_DIR}." | tee -a "${LOG_FILE}" >&2
    exit 1
  fi
fi

END_TIME=$(date +%s)
echo "=== Build finished in $((END_TIME - START_TIME))s ===" | tee -a "${LOG_FILE}"
ls -lh "${OUT_DIR}" | tee -a "${LOG_FILE}"
