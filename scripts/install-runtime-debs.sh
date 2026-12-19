#!/usr/bin/env bash
set -euo pipefail

# Safely install exact package=version .debs incrementally into build/runtime-rootfs.
# Usage: ./scripts/install-runtime-debs.sh geniusros-branding=0.1.2-dev gnome-shell=50.1-0ubuntu1.5+geniusros7 gnome-control-center=1:50.3-0ubuntu0.3+geniusros14
#
# Guarantees:
# - Never recreates build/runtime-rootfs.
# - Refuses to run if mounts already exist under build/runtime-rootfs.
# - Tracks ONLY mounts created by this script and unmounts in reverse order (no forced lazy unmount).
# - Selects exact Package/Version pairs via dpkg-deb metadata, excluding *-dev and *-dbgsym packages.
# - Updates manifests/resolved-packages.txt and runs audit-runtime-rootfs.sh + validate-desktop-runtime.sh.

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <package=version> [<package=version> ...]" >&2
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
PKG_ROOT="${ROOT_DIR}/build/packages"
LOCK_FILE="${ROOT_DIR}/build/build.lock"

if [[ ! -d "${RUNTIME_ROOTFS}" ]]; then
  echo "ERROR: ${RUNTIME_ROOTFS} does not exist." >&2
  exit 1
fi

if mount | awk '{print $3}' | grep -q "^${RUNTIME_ROOTFS}/"; then
  echo "ERROR: Existing mounts detected under ${RUNTIME_ROOTFS}. Resolve them before running this script." >&2
  mount | grep "${RUNTIME_ROOTFS}/" >&2
  exit 1
fi

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another build or install is already running." >&2
  exit 1
fi

# Resolve exact .deb paths using Debian metadata (never loose globs).
SELECTED_DEBS=()
RUN_INITRAMFS=false
for spec in "$@"; do
  REQ_PKG="${spec%%=*}"
  REQ_VER="${spec#*=}"
  if [[ -z "${REQ_PKG}" || -z "${REQ_VER}" || "${REQ_PKG}" == "${REQ_VER}" ]]; then
    echo "ERROR: Invalid spec '${spec}'. Expected <package=version>." >&2
    exit 1
  fi
  FOUND_ANY=0
  while IFS= read -r -d '' deb; do
    PKG_NAME="$(dpkg-deb -f "${deb}" Package 2>/dev/null || true)"
    PKG_VER="$(dpkg-deb -f "${deb}" Version 2>/dev/null || true)"
    if [[ "${PKG_VER}" != "${REQ_VER}" ]]; then
      continue
    fi
    # Exclude debug packages and C header -dev packages (never exclude geniusros-branding 0.1.x-dev).
    if [[ "${PKG_NAME}" == *-dbgsym || ( "${PKG_NAME}" == *-dev && "${PKG_NAME}" != "geniusros-branding" ) ]]; then
      continue
    fi
    if [[ "${PKG_NAME}" == "${REQ_PKG}" ]]; then
      SELECTED_DEBS+=("${deb}")
      FOUND_ANY=1
      if [[ "${PKG_NAME}" == "geniusros-branding" || "${PKG_NAME}" == "casper" ]]; then
        RUN_INITRAMFS=true
      fi
    elif [[ "${PKG_NAME}" == "${REQ_PKG}-"* ]]; then
      if dpkg-query --admindir="${RUNTIME_ROOTFS}/var/lib/dpkg" -W -f='${Status}' "${PKG_NAME}" 2>/dev/null | grep -q "install ok installed"; then
        SELECTED_DEBS+=("${deb}")
        FOUND_ANY=1
      fi
    fi
  done < <(find "${PKG_ROOT}" -maxdepth 2 -type f -name "*.deb" -print0 | sort -z)

  if [[ ${FOUND_ANY} -eq 0 ]]; then
    echo "ERROR: No .deb matched ${REQ_PKG}=${REQ_VER} under ${PKG_ROOT}" >&2
    exit 1
  fi
done

echo "=== Selected exact packages ==="
for d in "${SELECTED_DEBS[@]}"; do
  echo "  $(dpkg-deb -f "${d}" Package)=$(dpkg-deb -f "${d}" Version)  (${d})"
done

sudo -v

STAGE_DIR="$(sudo mktemp -d "${RUNTIME_ROOTFS}/tmp/geniusros-install-XXXXXX")"
STAGE_IN="/tmp/$(basename "${STAGE_DIR}")"
CREATED_MOUNTS=()

cleanup() {
  local idx
  for (( idx=${#CREATED_MOUNTS[@]}-1; idx>=0; idx-- )); do
    local mp="${CREATED_MOUNTS[$idx]}"
    if mountpoint -q "${mp}" 2>/dev/null; then
      sudo umount "${mp}"
    fi
  done
  sudo rm -rf "${STAGE_DIR}"
}
trap cleanup EXIT INT TERM

mount_tracked() {
  local mp="$1"
  shift
  sudo mount "$@" "${mp}"
  CREATED_MOUNTS+=("${mp}")
}

sudo cp -v "${SELECTED_DEBS[@]}" "${STAGE_DIR}/"

mount_tracked "${RUNTIME_ROOTFS}/dev" --bind /dev
mount_tracked "${RUNTIME_ROOTFS}/dev/pts" -t devpts devpts -o gid=5,mode=620
mount_tracked "${RUNTIME_ROOTFS}/proc" -t proc proc
mount_tracked "${RUNTIME_ROOTFS}/sys" -t sysfs sysfs

CHROOT_CMD="set -euo pipefail; dpkg -i '${STAGE_IN}'/*.deb; apt-get check; dpkg --audit"
if [[ "${RUN_INITRAMFS}" == "true" ]]; then
  CHROOT_CMD="${CHROOT_CMD}; if command -v update-initramfs >/dev/null 2>&1; then update-initramfs -u; fi"
fi

sudo chroot "${RUNTIME_ROOTFS}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "${CHROOT_CMD}"

# Clean unmount happens in trap (strict reverse order, no lazy unmount).
trap - EXIT INT TERM
cleanup

echo "=== Updating manifests/resolved-packages.txt ==="
dpkg-query --admindir="${RUNTIME_ROOTFS}/var/lib/dpkg" -W > "${ROOT_DIR}/manifests/resolved-packages.txt"

echo "=== Running runtime audit and desktop validation ==="
"${ROOT_DIR}/scripts/audit-runtime-rootfs.sh"
"${ROOT_DIR}/scripts/validate-desktop-runtime.sh"
echo "=== Incremental installation complete ==="
