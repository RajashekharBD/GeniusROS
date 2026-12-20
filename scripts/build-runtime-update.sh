#!/usr/bin/env bash
set -euo pipefail

# Safely install missing required manifest packages + latest geniusros-branding
# into build/runtime-rootfs, audit, back up the existing ISO, and build a
# validated ZSTD ISO via existing GeniusROS scripts.
# Usage: ./scripts/build-runtime-update.sh [extra-package ...]

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
DPKG_ADMIN="${RUNTIME_ROOTFS}/var/lib/dpkg"
MANIFEST="${ROOT_DIR}/manifests/minimal-packages.json"
LOCK_FILE="${ROOT_DIR}/build/build.lock"
ISO_DIR="${ROOT_DIR}/build/iso"
ISO_OUT="${ISO_DIR}/GeniusROS-runtime-test-amd64.iso"

if [[ ! -d "${RUNTIME_ROOTFS}" ]]; then
  echo "ERROR: ${RUNTIME_ROOTFS} not found." >&2
  exit 1
fi
if [[ ! -f "${MANIFEST}" ]]; then
  echo "ERROR: Manifest not found: ${MANIFEST}" >&2
  exit 1
fi
if mount | awk '{print $3}' | grep -q "^${RUNTIME_ROOTFS}/"; then
  echo "ERROR: Existing mounts detected under ${RUNTIME_ROOTFS}. Resolve them before running." >&2
  mount | grep "${RUNTIME_ROOTFS}/" >&2
  exit 1
fi

mkdir -p "${ROOT_DIR}/build" "${ISO_DIR}"
exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another build or install is already running." >&2
  exit 1
fi

sudo -v

# Collect REQUIRED packages from manifest + gnome-software-plugin-snap + CLI extras
mapfile -t TARGET_PKGS < <(python3 - "${MANIFEST}" "$@" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
pkgs = []
for tiers in data["categories"].values():
    pkgs.extend(tiers.get("REQUIRED", []))
pkgs.extend(["gnome-software-plugin-snap", "gamemode", "calamares", "efibootmgr", "rsync"])
pkgs.extend(sys.argv[2:])
seen = set()
for p in pkgs:
    if p and p not in seen:
        seen.add(p)
        print(p)
PY
)

MISSING_PKGS=()
for pkg in "${TARGET_PKGS[@]}"; do
  if ! dpkg-query --admindir="${DPKG_ADMIN}" -W -f='${Status}' "${pkg}" 2>/dev/null | grep -q "install ok installed"; then
    MISSING_PKGS+=("${pkg}")
  fi
done

CREATED_MOUNTS=()
POLICY_RC="${RUNTIME_ROOTFS}/usr/sbin/policy-rc.d"
POLICY_BACKUP=""
POLICY_EXISTED=false

cleanup() {
  local idx mp
  if [[ "${POLICY_EXISTED}" == "true" && -n "${POLICY_BACKUP}" && -f "${POLICY_BACKUP}" ]]; then
    sudo cp -a "${POLICY_BACKUP}" "${POLICY_RC}" || true
    rm -f "${POLICY_BACKUP}" || true
  else
    sudo rm -f "${POLICY_RC}" || true
  fi
  for (( idx=${#CREATED_MOUNTS[@]}-1; idx>=0; idx-- )); do
    mp="${CREATED_MOUNTS[$idx]}"
    if mountpoint -q "${mp}" 2>/dev/null; then
      sudo umount "${mp}" || true
    fi
  done
}
trap cleanup EXIT INT TERM

mount_tracked() {
  local mp="$1"
  shift
  sudo mount "$@" "${mp}"
  CREATED_MOUNTS+=("${mp}")
}

if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
  echo "=== Installing missing packages in runtime-rootfs: ${MISSING_PKGS[*]} ==="
  if sudo test -e "${POLICY_RC}"; then
    POLICY_EXISTED=true
    POLICY_BACKUP="$(mktemp /tmp/geniusros-policy-rc.XXXXXX)"
    sudo cp -a "${POLICY_RC}" "${POLICY_BACKUP}"
  fi
  printf '#!/bin/sh\nexit 101\n' | sudo tee "${POLICY_RC}" >/dev/null
  sudo chmod 0755 "${POLICY_RC}"

  mount_tracked "${RUNTIME_ROOTFS}/dev" --bind /dev
  mount_tracked "${RUNTIME_ROOTFS}/dev/pts" -t devpts devpts -o gid=5,mode=620
  mount_tracked "${RUNTIME_ROOTFS}/proc" -t proc proc
  mount_tracked "${RUNTIME_ROOTFS}/sys" -t sysfs sysfs

  sudo chroot "${RUNTIME_ROOTFS}" env \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    DEBIAN_FRONTEND=noninteractive \
    bash -c "
      set -euo pipefail
      apt-get update
      apt-get install -y --no-install-recommends ${MISSING_PKGS[*]}
      apt-get check
      dpkg --audit
    " </dev/null

  cleanup
  POLICY_EXISTED=false
  CREATED_MOUNTS=()
else
  echo "=== All required manifest packages are already installed ==="
fi

if mount | awk '{print $3}' | grep -q "^${RUNTIME_ROOTFS}/"; then
  echo "ERROR: Unsafe leftover mounts detected under ${RUNTIME_ROOTFS}. Aborting ISO generation." >&2
  mount | grep "${RUNTIME_ROOTFS}/" >&2
  exit 1
fi

BRANDING_VER="$(awk -F': ' '/^Version:/{print $2; exit}' "${ROOT_DIR}/packages/geniusros-branding/DEBIAN/control")"
BRANDING_DEB="${ROOT_DIR}/build/packages/geniusros-branding/geniusros-branding_${BRANDING_VER}_all.deb"
INSTALLED_BRANDING="$(dpkg-query --admindir="${DPKG_ADMIN}" -W -f='${Version}' geniusros-branding 2>/dev/null || true)"

# Release lock before delegating to install-runtime-debs.sh (which acquires build.lock).
exec 9>&-

if [[ -f "${BRANDING_DEB}" && "${INSTALLED_BRANDING}" != "${BRANDING_VER}" ]]; then
  echo "=== Installing geniusros-branding=${BRANDING_VER} via install-runtime-debs.sh ==="
  "${ROOT_DIR}/scripts/install-runtime-debs.sh" "geniusros-branding=${BRANDING_VER}"
else
  echo "=== Regenerating resolved manifest and running runtime audit ==="
  dpkg-query --admindir="${DPKG_ADMIN}" -W > "${ROOT_DIR}/manifests/resolved-packages.txt"
  "${ROOT_DIR}/scripts/audit-runtime-rootfs.sh"
  "${ROOT_DIR}/scripts/validate-desktop-runtime.sh"
fi

if mount | awk '{print $3}' | grep -q "^${RUNTIME_ROOTFS}/"; then
  echo "ERROR: Unsafe mounts detected under ${RUNTIME_ROOTFS} before ISO build. Aborting." >&2
  exit 1
fi

if [[ -f "${ISO_OUT}" ]]; then
  BACKUP_ISO="${ISO_DIR}/GeniusROS-runtime-test-amd64-backup-$(date +%Y%m%d-%H%M%S).iso"
  echo "=== Preserving previous ISO -> $(basename "${BACKUP_ISO}") ==="
  cp -a --no-clobber "${ISO_OUT}" "${BACKUP_ISO}"
fi

echo "=== Building and validating ZSTD ISO ==="
"${ROOT_DIR}/scripts/build-dev-iso.sh" --zstd

echo "=== ISO Summary ==="
ls -lh "${ISO_OUT}"
sha256sum "${ISO_OUT}"
