#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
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

export XDG_CONFIG_HOME="${ISOLATED_HOME}/.config"
export XDG_DATA_HOME="${ISOLATED_HOME}/.local/share"
export XDG_CACHE_HOME="${ISOLATED_HOME}/.cache"
mkdir -p "${XDG_CONFIG_HOME}" "${XDG_DATA_HOME}" "${XDG_CACHE_HOME}"

echo "=== Launching isolated Mutter Development Kit (Ubuntu mode) ==="
echo "Note: Uses host /usr/bin/gnome-shell for rapid UI prototyping."
echo "      Use VirtualBox ISO (build/iso/GeniusROS-runtime-test-amd64.iso) for compiled .deb verification."
echo "Log file: ${LOG_FILE}"

dbus-run-session -- /usr/bin/gnome-shell --devkit --wayland --mode=ubuntu 2>&1 | tee "${LOG_FILE}"
