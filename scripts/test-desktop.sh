#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYSROOT="${ROOT_DIR}/build/devkit-sysroot"
LOCK_FILE="${ROOT_DIR}/build/test-desktop.lock"
LOG_FILE="${ROOT_DIR}/build/logs/test-desktop.log"
ISOLATED_HOME="$(mktemp -d /tmp/geniusros-devkit-XXXXXX)"

mkdir -p "${ROOT_DIR}/build/logs"

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: Another devkit desktop session is already running." >&2
  exit 1
fi

cleanup() {
  rm -rf "${ISOLATED_HOME}"
}
trap cleanup EXIT INT TERM

echo "=== Staging locally compiled GNOME Shell & Extensions into ${SYSROOT} ==="
rm -rf "${SYSROOT}"
mkdir -p "${SYSROOT}"

DEBS=(
  "${ROOT_DIR}/build/packages/gnome-shell/gnome-shell_50.1-0ubuntu1.5_amd64.deb"
  "${ROOT_DIR}/build/packages/gnome-shell/gnome-shell-common_50.1-0ubuntu1.5_all.deb"
  "${ROOT_DIR}/build/packages/gnome-shell/gnome-shell-extension-prefs_50.1-0ubuntu1.5_amd64.deb"
  "${ROOT_DIR}/build/packages/gnome-shell-ubuntu-extensions/gnome-shell-ubuntu-extensions_50.26.04.8ubuntu+geniusros1_all.deb"
)

for deb in "${DEBS[@]}"; do
  if [[ ! -f "${deb}" ]]; then
    echo "ERROR: Required local package missing: ${deb}" >&2
    exit 1
  fi
  dpkg-deb -x "${deb}" "${SYSROOT}"
done

if [[ ! -x "${SYSROOT}/usr/bin/gnome-shell" ]]; then
  echo "ERROR: Local gnome-shell binary missing in ${SYSROOT}" >&2
  exit 1
fi
if [[ ! -d "${SYSROOT}/usr/share/gnome-shell/extensions/ubuntu-dock@ubuntu.com" ]]; then
  echo "ERROR: Local ubuntu-dock@ubuntu.com missing in ${SYSROOT}" >&2
  exit 1
fi

# Compile GSettings schemas in isolated sysroot
mkdir -p "${SYSROOT}/usr/share/glib-2.0/schemas"
glib-compile-schemas "${SYSROOT}/usr/share/glib-2.0/schemas"

echo "=== Verifying loaded binary & extension paths ==="
echo "GNOME Shell binary: ${SYSROOT}/usr/bin/gnome-shell"
echo "Extension path:     ${SYSROOT}/usr/share/gnome-shell/extensions/ubuntu-dock@ubuntu.com"
echo "Log file:           ${LOG_FILE}"

export PATH="${SYSROOT}/usr/bin:${PATH}"
export LD_LIBRARY_PATH="${SYSROOT}/usr/lib/gnome-shell:${SYSROOT}/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
export LD_PRELOAD="${SYSROOT}/usr/lib/gnome-shell/libgnome-shell.so"
export GI_TYPELIB_PATH="${SYSROOT}/usr/lib/gnome-shell:/usr/lib/x86_64-linux-gnu/mutter-18:/usr/lib/x86_64-linux-gnu/girepository-1.0:/usr/lib/girepository-1.0"
export XDG_DATA_DIRS="${SYSROOT}/usr/share:/usr/share/ubuntu:/usr/local/share:/usr/share"
export GSETTINGS_SCHEMA_DIR="${SYSROOT}/usr/share/glib-2.0/schemas"
export XDG_CONFIG_HOME="${ISOLATED_HOME}/.config"
export XDG_DATA_HOME="${ISOLATED_HOME}/.local/share"
export XDG_CACHE_HOME="${ISOLATED_HOME}/.cache"
export GNOME_SHELL_SLOWDOWN_FACTOR=1.0
mkdir -p "${XDG_CONFIG_HOME}" "${XDG_DATA_HOME}" "${XDG_CACHE_HOME}"

echo "=== Launching isolated Mutter Development Kit (Ubuntu mode) ==="
dbus-run-session -- "${SYSROOT}/usr/bin/gnome-shell" --devkit --wayland --mode=ubuntu 2>&1 | tee "${LOG_FILE}"
