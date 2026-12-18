#!/usr/bin/env bash
set -euo pipefail

# Persistent incremental Meson/Ninja build for GNOME Control Center inside build/build-chroot.
# Never modifies source/, host system packages, build/runtime-rootfs, build/packages, or build/iso.

CLEAN=false
for arg in "$@"; do
  case "${arg}" in
    --clean) CLEAN=true ;;
    *)
      echo "Usage: $0 [--clean]" >&2
      exit 1
      ;;
  esac
done

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROOT_DIR="${ROOT_DIR}/build/build-chroot"
SRC_DIR="${ROOT_DIR}/source/gnome-control-center"
PATCH_DIR="${ROOT_DIR}/patches/gnome-control-center"
DEV_DIR_IN="/tmp/geniusros-dev-gcc"
DEV_DIR="${CHROOT_DIR}${DEV_DIR_IN}"
WORK_SRC="${DEV_DIR}/src"
OUT_DIR="${ROOT_DIR}/build/dev-gcc"
OUT_BIN="${OUT_DIR}/bin/gnome-control-center"
LOG_FILE="${ROOT_DIR}/build/logs/dev-build-gcc.log"
LOCK_FILE="${ROOT_DIR}/build/build.lock"

if [[ ! -d "${CHROOT_DIR}" ]]; then
  echo "ERROR: Build chroot not found at ${CHROOT_DIR}." >&2
  exit 1
fi
if [[ ! -d "${SRC_DIR}" ]]; then
  echo "ERROR: Upstream source not found at ${SRC_DIR}." >&2
  exit 1
fi

mkdir -p "${OUT_DIR}/bin" "${ROOT_DIR}/build/logs"
: > "${LOG_FILE}"

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another build is already running (lock: ${LOCK_FILE})." >&2
  exit 1
fi

sudo -v
START_TIME="$(date +%s)"

if [[ "${CLEAN}" == "true" ]]; then
  echo "=== Cleaning persistent dev build directory ==="
  sudo rm -rf "${DEV_DIR}"
fi

if [[ ! -d "${WORK_SRC}" ]]; then
  echo "=== Initializing persistent Control Center dev tree (one-time) ==="
  sudo mkdir -p "${DEV_DIR}"
  sudo cp -a --reflink=auto "${SRC_DIR}" "${WORK_SRC}"
fi

# Refresh only patched files from clean source/ + current patches/ so Ninja rebuilds only modified targets.
echo "=== Syncing tracked patches onto persistent dev tree ===" | tee -a "${LOG_FILE}"
STAGE_TMP="$(mktemp -d /tmp/geniusros-dev-patch-XXXXXX)"
trap 'rm -rf "${STAGE_TMP}"' EXIT
cp -a "${SRC_DIR}/panels" "${SRC_DIR}/shell" "${STAGE_TMP}/"

GENIUS_PATCHES=()
if [[ -f "${PATCH_DIR}/order.txt" ]]; then
  while IFS= read -r patch_name; do
    [[ -z "${patch_name}" || "${patch_name}" == \#* ]] && continue
    if [[ ! -f "${PATCH_DIR}/${patch_name}" ]]; then
      echo "ERROR: Missing patch listed in ${PATCH_DIR}/order.txt: ${patch_name}" | tee -a "${LOG_FILE}" >&2
      exit 1
    fi
    GENIUS_PATCHES+=("${PATCH_DIR}/${patch_name}")
  done < "${PATCH_DIR}/order.txt"
  echo "Using explicit patch order from ${PATCH_DIR}/order.txt (${#GENIUS_PATCHES[@]} patches)" | tee -a "${LOG_FILE}"
else
  shopt -s nullglob
  GENIUS_PATCHES=("${PATCH_DIR}"/*.patch)
  shopt -u nullglob
fi

for p in "${GENIUS_PATCHES[@]}"; do
  p_base="$(basename "${p}")"
  echo "Applying patch (zero fuzz): ${p_base}" | tee -a "${LOG_FILE}"
  if ! patch -p1 --fuzz=0 -d "${STAGE_TMP}" < "${p}" >> "${LOG_FILE}" 2>&1; then
    echo "ERROR: Patch failed with --fuzz=0: ${p_base}" | tee -a "${LOG_FILE}" >&2
    echo "ERROR: Diagnostic log: ${LOG_FILE}" >&2
    find "${STAGE_TMP}" -name "*.rej" -print -exec cat {} + >> "${LOG_FILE}" 2>/dev/null || true
    find "${STAGE_TMP}" -name "*.rej" >&2 || true
    exit 1
  fi
done

# Copy back only files whose contents differ (preserves timestamps on unchanged files for Ninja caching).
python3 - "${STAGE_TMP}" "${WORK_SRC}" <<'PY'
import filecmp, pathlib, shutil, subprocess, sys
src_root = pathlib.Path(sys.argv[1])
dst_root = pathlib.Path(sys.argv[2])
updated = 0
for sub in ("panels", "shell"):
    base = src_root / sub
    for p in base.rglob("*"):
        if not p.is_file():
            continue
        rel = p.relative_to(src_root)
        dst = dst_root / rel
        if not dst.exists() or not filecmp.cmp(p, dst, shallow=False):
            subprocess.run(["sudo", "cp", "-f", str(p), str(dst)], check=True)
            updated += 1
print(f"Synced {updated} modified file(s) (unchanged timestamps preserved for Ninja)")
PY

echo "=== Running incremental Meson/Ninja build inside build-chroot ==="
sudo chroot "${CHROOT_DIR}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  bash -c "
    set -euo pipefail
    cd '${DEV_DIR_IN}/src'
    if [[ ! -f _build/build.ninja ]]; then
      meson setup _build --prefix=/usr --buildtype=debugoptimized -Dtests=false -Ddocumentation=false
    fi
    ninja -C _build shell/gnome-control-center
  " </dev/null

sudo cp -f "${WORK_SRC}/_build/shell/gnome-control-center" "${OUT_BIN}"
sudo chown "$(id -u):$(id -g)" "${OUT_BIN}"
chmod 0755 "${OUT_BIN}"

if [[ -f "${WORK_SRC}/_build/panels/ubuntu/gnome-ubuntu-panel.desktop" ]]; then
  sudo cp -f "${WORK_SRC}/_build/panels/ubuntu/gnome-ubuntu-panel.desktop" "${OUT_DIR}/gnome-ubuntu-panel.desktop"
  sudo chown "$(id -u):$(id -g)" "${OUT_DIR}/gnome-ubuntu-panel.desktop"
fi

END_TIME="$(date +%s)"
echo "=== Incremental Control Center build finished in $((END_TIME - START_TIME))s ==="
ls -lh "${OUT_BIN}"
