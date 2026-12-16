#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_ROOTFS="${ROOT_DIR}/build/rootfs"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
LOG_FILE="${ROOT_DIR}/build/logs/prepare-runtime-rootfs.log"
LOCK_FILE="${ROOT_DIR}/build/build.lock"

if [[ ! -d "${BASE_ROOTFS}" ]]; then
  echo "ERROR: Baseline rootfs not found at ${BASE_ROOTFS}." >&2
  exit 1
fi

mkdir -p "${ROOT_DIR}/build/logs"

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another build is running." >&2
  exit 1
fi

sudo -v

cleanup_mounts() {
  for m in dev/pts dev proc sys; do
    if mountpoint -q "${RUNTIME_ROOTFS}/${m}" 2>/dev/null; then
      sudo umount -lf "${RUNTIME_ROOTFS}/${m}" || true
    fi
  done
}
trap cleanup_mounts EXIT INT TERM

echo "=== Creating runtime-rootfs from baseline rootfs ===" | tee "${LOG_FILE}"
sudo rm -rf "${RUNTIME_ROOTFS}"
sudo cp -a --reflink=auto "${BASE_ROOTFS}" "${RUNTIME_ROOTFS}"

sudo mkdir -p "${RUNTIME_ROOTFS}/tmp/local-debs"
LOCAL_DEBS=()
for pkg_dir in gnome-shell gnome-control-center geniusros-branding; do
  if [[ -d "${ROOT_DIR}/build/packages/${pkg_dir}" ]]; then
    while IFS= read -r deb; do
      LOCAL_DEBS+=("${deb}")
    done < <(find "${ROOT_DIR}/build/packages/${pkg_dir}" -maxdepth 1 -name "*.deb" ! -name "gnome-control-center-dev_*" | sort)
  fi
done
# For gnome-shell-ubuntu-extensions and casper, select highest version via dpkg --compare-versions
for pkg_name in gnome-shell-ubuntu-extensions casper; do
  BEST_DEB=""
  BEST_VER=""
  while IFS= read -r deb; do
    ver="$(dpkg-deb -f "${deb}" Version)"
    if [[ -z "${BEST_VER}" ]] || dpkg --compare-versions "${ver}" gt "${BEST_VER}"; then
      BEST_VER="${ver}"
      BEST_DEB="${deb}"
    fi
  done < <(find "${ROOT_DIR}/build/packages/${pkg_name}" -maxdepth 1 -name "${pkg_name}_*+geniusros*.deb" 2>/dev/null)
  if [[ -n "${BEST_DEB}" ]]; then
    LOCAL_DEBS+=("${BEST_DEB}")
  fi
done

sudo cp -v "${LOCAL_DEBS[@]}" "${RUNTIME_ROOTFS}/tmp/local-debs/" | tee -a "${LOG_FILE}"

sudo mount --bind /dev "${RUNTIME_ROOTFS}/dev"
sudo mount -t devpts devpts "${RUNTIME_ROOTFS}/dev/pts" -o gid=5,mode=620
sudo mount -t proc proc "${RUNTIME_ROOTFS}/proc"
sudo mount -t sysfs sysfs "${RUNTIME_ROOTFS}/sys"

sudo chroot "${RUNTIME_ROOTFS}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "
    set -euo pipefail
    dpkg -i /tmp/local-debs/*.deb || true
    apt-get update
    apt-get -f install -y
    apt-get check
    dpkg --audit
    if command -v update-initramfs >/dev/null 2>&1; then
      update-initramfs -u
    fi
    for req_pkg in gnome-shell gnome-control-center gnome-shell-ubuntu-extensions geniusros-branding; do
      dpkg-query -W -f='\${Status}\n' \"\${req_pkg}\" | grep -q 'install ok installed'
    done
  " </dev/null 2>&1 | tee -a "${LOG_FILE}"

sudo rm -rf "${RUNTIME_ROOTFS}/tmp/local-debs"

cleanup_mounts
if mount | grep -q "${RUNTIME_ROOTFS}"; then
  echo "ERROR: Leftover mounts detected under ${RUNTIME_ROOTFS}" >&2
  exit 1
fi

echo "=== Verifying installed gnome-shell binary and GResource checksums ===" | tee -a "${LOG_FILE}"
sha256sum "${RUNTIME_ROOTFS}/usr/bin/gnome-shell" "${RUNTIME_ROOTFS}/usr/share/gnome-shell/gnome-shell-theme.gresource" | tee -a "${LOG_FILE}"
sudo du -shx "${RUNTIME_ROOTFS}" | tee -a "${LOG_FILE}"
