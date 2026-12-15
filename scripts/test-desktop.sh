#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
LOCK_FILE="${ROOT_DIR}/build/test-desktop.lock"
LOG_FILE="${ROOT_DIR}/build/logs/test-desktop.log"

# 1. Automatically detect WSL2
is_wsl2=false
if grep -q Microsoft /proc/version 2>/dev/null || [[ -n "${WSL_INTEROP}" ]]; then
  is_wsl2=true
fi

ISOLATED_HOME="$(mktemp -d /tmp/geniusros-mdk-XXXXXX)"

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

if [[ ! -d "${RUNTIME_ROOTFS}/usr/share/gnome-shell/extensions/ubuntu-dock@ubuntu.com" ]]; then
  echo "ERROR: Modified ubuntu-dock@ubuntu.com not found in ${RUNTIME_ROOTFS}" >&2
  exit 1
fi

# WSL2-specific environment configuration
if [[ "${is_wsl2}" == "true" ]]; then
  export GALLIUM_DRIVER=d3d12
  X11_OPTS="--no-x11"
else
  X11_OPTS=""
fi

export XDG_CONFIG_HOME="${ISOLATED_HOME}/.config"
export XDG_DATA_HOME="${ISOLATED_HOME}/.local/share"
export XDG_CACHE_HOME="${ISOLATED_HOME}/.cache"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
SCHEMA_DIR="${ISOLATED_HOME}/schemas"
SYS_DATA_DIR="${ISOLATED_HOME}/system-data"
EXT_DIR="${SYS_DATA_DIR}/gnome-shell/extensions"
mkdir -p "${XDG_CONFIG_HOME}" "${XDG_DATA_HOME}" "${XDG_CACHE_HOME}" "${SCHEMA_DIR}" "${EXT_DIR}"

# 1. Stage modified Ubuntu Dock extension via XDG_DATA_DIRS so GNOME Shell loads it as a SYSTEM
#    extension ahead of /usr/share/gnome-shell/extensions (Ubuntu mode rejects PER_USER overrides).
cp -a "${RUNTIME_ROOTFS}/usr/share/gnome-shell/extensions/ubuntu-dock@ubuntu.com" "${EXT_DIR}/"
export XDG_DATA_DIRS="${SYS_DATA_DIR}:${XDG_DATA_DIRS:-/usr/share/ubuntu:/usr/share/gnome:/usr/local/share:/usr/share}"

# 2. Build isolated GSettings schemas from runtime-rootfs + 99_geniusros override
cp -a "${RUNTIME_ROOTFS}/usr/share/glib-2.0/schemas/"*.xml "${SCHEMA_DIR}/"
cp -a "${RUNTIME_ROOTFS}/usr/share/glib-2.0/schemas/"*.override "${SCHEMA_DIR}/" 2>/dev/null || true
if [[ -f "${ROOT_DIR}/packages/geniusros-branding/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override" ]]; then
  rm -f "${SCHEMA_DIR}/90_geniusros-branding.gschema.override"
  cp -a "${ROOT_DIR}/packages/geniusros-branding/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override" "${SCHEMA_DIR}/"
fi
glib-compile-schemas "${SCHEMA_DIR}"

# 3. Override D-Bus activation for org.gnome.Settings so it always launches runtime-rootfs Control Center
DBUS_SVC_DIR="${XDG_DATA_HOME}/dbus-1/services"
mkdir -p "${DBUS_SVC_DIR}"
cat <<EOF > "${DBUS_SVC_DIR}/org.gnome.Settings.service"
[D-BUS Service]
Name=org.gnome.Settings
Exec=${RUNTIME_ROOTFS}/usr/bin/gnome-control-center --gapplication-service
EOF

# 4. Stage GeniusROS Desktop panel metadata so title shows "GeniusROS Desktop"
APP_DIR="${XDG_DATA_HOME}/applications"
mkdir -p "${APP_DIR}"
if [[ -f "${RUNTIME_ROOTFS}/usr/share/applications/gnome-ubuntu-panel.desktop" ]]; then
  cp -a "${RUNTIME_ROOTFS}/usr/share/applications/gnome-ubuntu-panel.desktop" "${APP_DIR}/"
fi

# 5. Provide an isolated writable dconf profile (shared by MDK shell and Control Center)
DCONF_PROFILE_FILE="${ISOLATED_HOME}/dconf-profile"
printf 'user-db:user\n' > "${DCONF_PROFILE_FILE}"

export GSETTINGS_SCHEMA_DIR="${SCHEMA_DIR}"
export DCONF_PROFILE="${DCONF_PROFILE_FILE}"
export XDG_CURRENT_DESKTOP="ubuntu:GNOME"

echo "=== Checking GSettings writability ==="
gsettings writable org.gnome.shell.extensions.dash-to-dock geniusros-floating-dock || true

# 9. Determine the correct patched GNOME Shell executable to use
#    On WSL2, use the patched shell from runtime-rootfs; on native Linux use system shell
GS_BIN="/usr/bin/gnome-shell"
if [[ "${is_wsl2}" == "true" ]]; then
  GS_BIN="${RUNTIME_ROOTFS}/usr/bin/gnome-shell"
  if [[ ! -x "${GS_BIN}" ]]; then
    echo "ERROR: Patched gnome-shell not found in runtime-rootfs" >&2
    exit 1
  fi
  echo "=== Using WSL2 patched GNOME Shell ==="
else
  GS_BIN="/usr/bin/gnome-shell"
fi

echo "=== Launching GeniusROS MDK ==="
echo "GNOME Shell:      ${GS_BIN} --devkit --wayland --mode=ubuntu ${X11_OPTS}"
echo "Loaded Dock Ext:  ${EXT_DIR}/ubuntu-dock@ubuntu.com"
echo "Control Center:   ${RUNTIME_ROOTFS}/usr/bin/gnome-control-center ubuntu"
echo "Schemas Dir:      ${SCHEMA_DIR}"
echo "Log file:         ${LOG_FILE}"

# Launch GNOME Shell and Control Center inside the same isolated D-Bus session
# Note: inner script uses single quotes to prevent outer-shell variable expansion
# All required variables are exported/initialized before this block
dbus-run-session -- bash -c '
  set -euo pipefail

  # GS_BIN, X11_OPTS, XDG_RUNTIME_DIR, GCC_BIN are inherited from the environment
  # Set by the outer script before dbus-run-session

  # Launch GeniusROS GNOME Shell (patched or system depending on platform)
  ${GS_BIN} --devkit --wayland --mode=ubuntu ${X11_OPTS} &
  SHELL_PID=$!

  # Wait for GNOME Shell to be ready by detecting a NEW Wayland socket that
  # was not present before this session started (reliable socket ownership check).
  EXISTING_WL=$(ls -1 "${XDG_RUNTIME_DIR}" | grep -E "^wayland-[0-9]+$" | sort || true)
  WAYLAND_DISPLAY=""
  for i in $(seq 1 120); do
    NEW_WL=$(comm -13 <(printf "%s\n" "${EXISTING_WL}") <(ls -1 "${XDG_RUNTIME_DIR}" | grep -E "^wayland-[0-9]+$" | sort || true) | tail -n 1 || true)
    if [[ -n "${NEW_WL}" ]]; then
      # Verify the socket is accessible and belongs to this session
      if [[ -S "${XDG_RUNTIME_DIR}/${NEW_WL}" ]]; then
        WAYLAND_DISPLAY="${NEW_WL}"
        break
      fi
    fi
    sleep 0.5
  done

  # Abort immediately if GNOME Shell crashed during startup
  if ! kill -0 "${SHELL_PID}" 2>/dev/null; then
    echo "ERROR: GNOME Shell crashed before becoming ready" >&2
    exit 1
  fi

  echo "Using nested WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-none}"

  # Start gsd-media-keys if Wayland display is available and not already running
  GSD_MK_PID=""
  if [[ -n "${WAYLAND_DISPLAY}" && -x /usr/libexec/gsd-media-keys ]]; then
    WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" /usr/libexec/gsd-media-keys &
    GSD_MK_PID=$!
    echo "Started gsd-media-keys PID=${GSD_MK_PID}"
  fi

  # Launch Control Center with the same Wayland display inside the isolated D-Bus session
  if [[ -n "${WAYLAND_DISPLAY}" && -x "${RUNTIME_ROOTFS}/usr/bin/gnome-control-center" ]]; then
    WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" "${RUNTIME_ROOTFS}/usr/bin/gnome-control-center" ubuntu &
  fi

  wait "${SHELL_PID}"
  if [[ -n "${GSD_MK_PID}" ]]; then
    kill "${GSD_MK_PID}" 2>/dev/null || true
  fi
' 2>&1 | tee "${LOG_FILE}"