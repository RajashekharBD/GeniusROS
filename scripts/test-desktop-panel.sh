#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
LOCK_FILE="${ROOT_DIR}/build/test-desktop.lock"
LOG_FILE="${ROOT_DIR}/build/logs/test-desktop-panel.log"
ISOLATED_HOME="$(mktemp -d /tmp/geniusros-mdk-panel-XXXXXX)"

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

SHELL_LIB="${RUNTIME_ROOTFS}/usr/lib/gnome-shell/libshell-18.so"
if [[ ! -f "${SHELL_LIB}" ]]; then
  echo "ERROR: Modified GNOME Shell library not found at ${SHELL_LIB}" >&2
  exit 1
fi

export XDG_CONFIG_HOME="${ISOLATED_HOME}/.config"
export XDG_DATA_HOME="${ISOLATED_HOME}/.local/share"
export XDG_CACHE_HOME="${ISOLATED_HOME}/.cache"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
SCHEMA_DIR="${ISOLATED_HOME}/schemas"
SYS_DATA_DIR="${ISOLATED_HOME}/system-data"
EXT_DIR="${SYS_DATA_DIR}/gnome-shell/extensions"
OVERLAY_DIR="${ISOLATED_HOME}/shell-ui-overlay"
mkdir -p "${XDG_CONFIG_HOME}" "${XDG_DATA_HOME}" "${XDG_CACHE_HOME}" "${SCHEMA_DIR}" "${EXT_DIR}" "${OVERLAY_DIR}"

# 1. Stage modified Ubuntu Dock extension via XDG_DATA_DIRS (SYSTEM extension override)
cp -a "${RUNTIME_ROOTFS}/usr/share/gnome-shell/extensions/ubuntu-dock@ubuntu.com" "${EXT_DIR}/"
export XDG_DATA_DIRS="${SYS_DATA_DIR}:${XDG_DATA_DIRS:-/usr/share/ubuntu:/usr/share/gnome:/usr/local/share:/usr/share}"

# 2. Extract actual compiled native panel.js, layout.js and overview.js from runtime-rootfs libshell-18.so
#    and overlay them onto host gnome-shell via GLib's native G_RESOURCE_OVERLAYS mechanism.
#    This avoids mixing incompatible libmutter/libshell libraries or duplicate ShellGlobal GTypes.
gresource extract "${SHELL_LIB}" /org/gnome/shell/ui/panel.js > "${OVERLAY_DIR}/panel.js"
gresource extract "${SHELL_LIB}" /org/gnome/shell/ui/layout.js > "${OVERLAY_DIR}/layout.js"
gresource extract "${SHELL_LIB}" /org/gnome/shell/ui/overview.js > "${OVERLAY_DIR}/overview.js"
export G_RESOURCE_OVERLAYS="/org/gnome/shell/ui/panel.js=${OVERLAY_DIR}/panel.js:/org/gnome/shell/ui/layout.js=${OVERLAY_DIR}/layout.js:/org/gnome/shell/ui/overview.js=${OVERLAY_DIR}/overview.js"

# 3. Build isolated GSettings schemas from runtime-rootfs + 99_ geniusros override
cp -a "${RUNTIME_ROOTFS}/usr/share/glib-2.0/schemas/"*.xml "${SCHEMA_DIR}/"
cp -a "${RUNTIME_ROOTFS}/usr/share/glib-2.0/schemas/"*.override "${SCHEMA_DIR}/" 2>/dev/null || true
if [[ -f "${ROOT_DIR}/packages/geniusros-branding/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override" ]]; then
  rm -f "${SCHEMA_DIR}/90_geniusros-branding.gschema.override"
  cp -a "${ROOT_DIR}/packages/geniusros-branding/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override" "${SCHEMA_DIR}/"
fi
glib-compile-schemas "${SCHEMA_DIR}"

# 4. Override D-Bus activation for org.gnome.Settings so it always launches runtime-rootfs Control Center
DBUS_SVC_DIR="${XDG_DATA_HOME}/dbus-1/services"
mkdir -p "${DBUS_SVC_DIR}"
cat <<EOF > "${DBUS_SVC_DIR}/org.gnome.Settings.service"
[D-BUS Service]
Name=org.gnome.Settings
Exec=${RUNTIME_ROOTFS}/usr/bin/gnome-control-center --gapplication-service
EOF

# 5. Stage GeniusROS Desktop panel metadata so title shows "GeniusROS Desktop"
APP_DIR="${XDG_DATA_HOME}/applications"
mkdir -p "${APP_DIR}"
if [[ -f "${RUNTIME_ROOTFS}/usr/share/applications/gnome-ubuntu-panel.desktop" ]]; then
  cp -a "${RUNTIME_ROOTFS}/usr/share/applications/gnome-ubuntu-panel.desktop" "${APP_DIR}/"
fi

# 6. Provide an isolated writable dconf profile (shared by MDK shell and Control Center)
DCONF_PROFILE_FILE="${ISOLATED_HOME}/dconf-profile"
printf 'user-db:user\n' > "${DCONF_PROFILE_FILE}"

export GSETTINGS_SCHEMA_DIR="${SCHEMA_DIR}"
export DCONF_PROFILE="${DCONF_PROFILE_FILE}"
export XDG_CURRENT_DESKTOP="ubuntu:GNOME"

echo "=== Checking GSettings writability ==="
gsettings writable org.gnome.shell geniusros-panel-floating || true
gsettings writable org.gnome.shell.extensions.dash-to-dock geniusros-floating-dock || true

echo "=== Launching interactive GeniusROS MDK (Phase 10 native panel overlay) ==="
echo "Host GNOME Shell: /usr/bin/gnome-shell --devkit --wayland --mode=ubuntu"
echo "Panel Overlay:    ${OVERLAY_DIR}/{panel.js,layout.js} (extracted from runtime-rootfs libshell-18.so)"
echo "Loaded Dock Ext:  ${EXT_DIR}/ubuntu-dock@ubuntu.com"
echo "Control Center:   ${RUNTIME_ROOTFS}/usr/bin/gnome-control-center ubuntu"
echo "Schemas Dir:      ${SCHEMA_DIR}"
echo "Log file:         ${LOG_FILE}"

dbus-run-session -- bash -c "
  set -euo pipefail
  EXISTING_WL=\$(ls -1 \"\${XDG_RUNTIME_DIR}\" | grep -E '^wayland-[0-9]+$' | sort || true)
  /usr/bin/gnome-shell --devkit --wayland --mode=ubuntu &
  SHELL_PID=\$!
  WAYLAND_DISPLAY=\"\"
  for i in \$(seq 1 60); do
    NEW_WL=\$(comm -13 <(printf '%s\n' \"\${EXISTING_WL}\") <(ls -1 \"\${XDG_RUNTIME_DIR}\" | grep -E '^wayland-[0-9]+$' | sort || true) | tail -n 1 || true)
    if [[ -n \"\${NEW_WL}\" ]]; then
      WAYLAND_DISPLAY=\"\${NEW_WL}\"
      break
    fi
    sleep 0.5
  done
  sleep 2
  echo \"Using nested WAYLAND_DISPLAY=\${WAYLAND_DISPLAY:-none}\"
  if [[ -n \"\${WAYLAND_DISPLAY}\" && -x \"${RUNTIME_ROOTFS}/usr/bin/gnome-control-center\" ]]; then
    WAYLAND_DISPLAY=\"\${WAYLAND_DISPLAY}\" \"${RUNTIME_ROOTFS}/usr/bin/gnome-control-center\" ubuntu &
  fi
  wait \"\${SHELL_PID}\"
" 2>&1 | tee "${LOG_FILE}"
