#!/usr/bin/env bash
set -euo pipefail

USE_DEV_GCC=false
USE_DEV_NAUTILUS=false
for arg in "$@"; do
  case "${arg}" in
    --dev-gcc) USE_DEV_GCC=true ;;
    --dev-nautilus) USE_DEV_NAUTILUS=true ;;
  esac
done

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
DEV_GCC_BIN="${ROOT_DIR}/build/dev-gcc/bin/gnome-control-center"
DEV_NAUT_BIN="${ROOT_DIR}/build/dev-nautilus/bin/nautilus"
DEV_NAUT_LIB="${ROOT_DIR}/build/dev-nautilus/lib"
DEV_NAUT_SCHEMA="${ROOT_DIR}/build/dev-nautilus/schemas/org.gnome.nautilus.gschema.xml"
if [[ "${USE_DEV_GCC}" == "true" ]]; then
  if [[ ! -x "${DEV_GCC_BIN}" ]]; then
    echo "ERROR: Incremental dev Control Center not found at ${DEV_GCC_BIN}. Run ./scripts/dev-build-gcc.sh first." >&2
    exit 1
  fi
  GCC_BIN="${DEV_GCC_BIN}"
else
  GCC_BIN="${RUNTIME_ROOTFS}/usr/bin/gnome-control-center"
fi
if [[ "${USE_DEV_NAUTILUS}" == "true" && ! -x "${DEV_NAUT_BIN}" ]]; then
  echo "ERROR: Incremental dev Nautilus not found at ${DEV_NAUT_BIN}. Run ./scripts/dev-build-nautilus.sh first." >&2
  exit 1
fi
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

# 2. Overlay modified native GNOME Shell UI JS files via GLib's G_RESOURCE_OVERLAYS.
#    Prefer applying tracked patches/gnome-shell/*.patch onto a clean temp copy of source/gnome-shell
#    so JS changes can be tested immediately without rebuilding Debian packages; fall back to runtime-rootfs libshell-18.so.
SHELL_LIB="${RUNTIME_ROOTFS}/usr/lib/gnome-shell/libshell-18.so"
PATCHED_GS="${ISOLATED_HOME}/gs-patched"
if [[ -d "${ROOT_DIR}/source/gnome-shell/js/ui" ]]; then
  mkdir -p "${PATCHED_GS}"
  cp -a "${ROOT_DIR}/source/gnome-shell/js" "${PATCHED_GS}/"
  cp -a "${ROOT_DIR}/source/gnome-shell/data" "${PATCHED_GS}/"
  shopt -s nullglob
  for p in "${ROOT_DIR}/patches/gnome-shell"/*.patch; do
    patch -p1 --fuzz=0 -d "${PATCHED_GS}" < "${p}" >/dev/null
  done
  shopt -u nullglob
  cp -f "${PATCHED_GS}/js/ui/panel.js" "${PATCHED_GS}/js/ui/layout.js" "${PATCHED_GS}/js/ui/overview.js" "${PATCHED_GS}/js/ui/quickSettings.js" "${PATCHED_GS}/js/ui/boxpointer.js" "${PATCHED_GS}/js/ui/messageTray.js" "${PATCHED_GS}/js/ui/messageList.js" "${PATCHED_GS}/js/ui/calendar.js" "${PATCHED_GS}/js/ui/dateMenu.js" "${PATCHED_GS}/js/ui/appDisplay.js" "${PATCHED_GS}/js/ui/overviewControls.js" "${PATCHED_GS}/js/ui/search.js" "${PATCHED_GS}/js/ui/swipeTracker.js" "${PATCHED_GS}/js/ui/windowManager.js" "${OVERLAY_DIR}/"
  OVERLAY_SOURCE="source/gnome-shell + patches/gnome-shell/*.patch"
elif [[ -f "${SHELL_LIB}" ]]; then
  for jsf in panel.js layout.js overview.js quickSettings.js boxpointer.js messageTray.js messageList.js calendar.js dateMenu.js appDisplay.js overviewControls.js search.js swipeTracker.js windowManager.js; do
    gresource extract "${SHELL_LIB}" "/org/gnome/shell/ui/${jsf}" > "${OVERLAY_DIR}/${jsf}"
  done
  OVERLAY_SOURCE="${SHELL_LIB}"
else
  echo "ERROR: Neither source/gnome-shell nor ${SHELL_LIB} found." >&2
  exit 1
fi
export G_RESOURCE_OVERLAYS="/org/gnome/shell/ui/panel.js=${OVERLAY_DIR}/panel.js:/org/gnome/shell/ui/layout.js=${OVERLAY_DIR}/layout.js:/org/gnome/shell/ui/overview.js=${OVERLAY_DIR}/overview.js:/org/gnome/shell/ui/quickSettings.js=${OVERLAY_DIR}/quickSettings.js:/org/gnome/shell/ui/boxpointer.js=${OVERLAY_DIR}/boxpointer.js:/org/gnome/shell/ui/messageTray.js=${OVERLAY_DIR}/messageTray.js:/org/gnome/shell/ui/messageList.js=${OVERLAY_DIR}/messageList.js:/org/gnome/shell/ui/calendar.js=${OVERLAY_DIR}/calendar.js:/org/gnome/shell/ui/dateMenu.js=${OVERLAY_DIR}/dateMenu.js:/org/gnome/shell/ui/appDisplay.js=${OVERLAY_DIR}/appDisplay.js:/org/gnome/shell/ui/overviewControls.js=${OVERLAY_DIR}/overviewControls.js:/org/gnome/shell/ui/search.js=${OVERLAY_DIR}/search.js:/org/gnome/shell/ui/swipeTracker.js=${OVERLAY_DIR}/swipeTracker.js:/org/gnome/shell/ui/windowManager.js=${OVERLAY_DIR}/windowManager.js"

# 3. Build isolated GSettings schemas from runtime-rootfs + 99_ geniusros override
cp -a "${RUNTIME_ROOTFS}/usr/share/glib-2.0/schemas/"*.xml "${SCHEMA_DIR}/"
cp -a "${RUNTIME_ROOTFS}/usr/share/glib-2.0/schemas/"*.override "${SCHEMA_DIR}/" 2>/dev/null || true
if [[ -f "${PATCHED_GS}/data/org.gnome.shell.gschema.xml.in" && -f "${SCHEMA_DIR}/org.gnome.shell.gschema.xml" ]]; then
  python3 - "${PATCHED_GS}/data/org.gnome.shell.gschema.xml.in" "${SCHEMA_DIR}/org.gnome.shell.gschema.xml" <<'PY'
import re, sys
src_txt = open(sys.argv[1]).read()
dst_txt = open(sys.argv[2]).read()
if "geniusros-quick-settings-corner-radius" not in dst_txt:
    keys = re.findall(r'    <key name="geniusros-quick-settings-[^"]+"[^>]*>.*?</key>\n', src_txt, re.S)
    anchor = '    <key name="welcome-dialog-last-shown-version" type="s">'
    if keys and anchor in dst_txt:
        dst_txt = dst_txt.replace(anchor, "".join(keys) + anchor, 1)
if "geniusros-notif-banner-corner-radius" not in dst_txt:
    keys = re.findall(r'    <key name="geniusros-(?:notif|calendar)-[^"]+"[^>]*>.*?</key>\n', src_txt, re.S)
    anchor = '    <key name="always-show-log-out" type="b">'
    if keys and anchor in dst_txt:
        dst_txt = dst_txt.replace(anchor, "".join(keys) + anchor, 1)
if "geniusros-launcher-icon-size" not in dst_txt:
    keys = re.findall(r'    <key name="geniusros-(?:launcher|overview|search)-[^"]+"[^>]*>.*?</key>\n', src_txt, re.S)
    anchor = '    <key name="command-history" type="as">'
    if keys and anchor in dst_txt:
        dst_txt = dst_txt.replace(anchor, "".join(keys) + anchor, 1)
if "geniusros-gestures-enabled" not in dst_txt:
    keys = re.findall(r'    <key name="geniusros-gestures?-[^"]+"[^>]*>.*?</key>\n', src_txt, re.S)
    anchor = '    <key name="looking-glass-history" type="as">'
    if keys and anchor in dst_txt:
        dst_txt = dst_txt.replace(anchor, "".join(keys) + anchor, 1)
if "geniusros-launcher-mode" not in dst_txt:
    keys = re.findall(r'    <key name="geniusros-launcher-(?:mode|position|width|height|container-|show-categories|show-suggested|animation-type)[^"]*"[^>]*>.*?</key>\n', src_txt, re.S)
    anchor = '    <key name="disable-extension-version-validation" type="b">'
    if keys and anchor in dst_txt:
        dst_txt = dst_txt.replace(anchor, "".join(keys) + anchor, 1)
if "geniusros-window-animations-enabled" not in dst_txt:
    keys = re.findall(r'    <key name="geniusros-win(?:dow|btn)-[^"]+"[^>]*>.*?</key>\n', src_txt, re.S)
    anchor = '    <key name="remember-mount-password" type="b">'
    if keys and anchor in dst_txt:
        dst_txt = dst_txt.replace(anchor, "".join(keys) + anchor, 1)
open(sys.argv[2], "w").write(dst_txt)
PY
fi
if [[ -f "${ROOT_DIR}/packages/geniusros-branding/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override" ]]; then
  rm -f "${SCHEMA_DIR}/90_geniusros-branding.gschema.override"
  cp -a "${ROOT_DIR}/packages/geniusros-branding/usr/share/glib-2.0/schemas/99_geniusros-branding.gschema.override" "${SCHEMA_DIR}/"
fi
if [[ "${USE_DEV_NAUTILUS}" == "true" && -f "${DEV_NAUT_SCHEMA}" ]]; then
  cp -f "${DEV_NAUT_SCHEMA}" "${SCHEMA_DIR}/org.gnome.nautilus.gschema.xml"
fi
glib-compile-schemas "${SCHEMA_DIR}"

# 4. Override D-Bus activation for org.gnome.Settings so it always launches runtime-rootfs Control Center
DBUS_SVC_DIR="${XDG_DATA_HOME}/dbus-1/services"
mkdir -p "${DBUS_SVC_DIR}"
cat <<EOF > "${DBUS_SVC_DIR}/org.gnome.Settings.service"
[D-BUS Service]
Name=org.gnome.Settings
Exec=${GCC_BIN} --gapplication-service
EOF

# 4b. When --dev-nautilus is set, override D-Bus activation & desktop entry so Dock,
#     Floating Launcher, Super+E, and Desktop Home icon all launch dev Nautilus inside MDK.
NAUT_STATUS="system"
if [[ "${USE_DEV_NAUTILUS}" == "true" ]]; then
  WRAP_BIN="${ISOLATED_HOME}/bin"
  mkdir -p "${WRAP_BIN}"
  NAUT_WRAP="${WRAP_BIN}/geniusros-dev-nautilus"
  cat <<EOF > "${NAUT_WRAP}"
#!/usr/bin/env bash
export LD_LIBRARY_PATH="${DEV_NAUT_LIB}\${LD_LIBRARY_PATH:+:\${LD_LIBRARY_PATH}}"
exec "${DEV_NAUT_BIN}" "\$@"
EOF
  chmod 0755 "${NAUT_WRAP}"
  cat <<EOF > "${DBUS_SVC_DIR}/org.gnome.Nautilus.service"
[D-BUS Service]
Name=org.gnome.Nautilus
Exec=${NAUT_WRAP} --gapplication-service
EOF
  cat <<EOF > "${DBUS_SVC_DIR}/org.freedesktop.FileManager1.service"
[D-BUS Service]
Name=org.freedesktop.FileManager1
Exec=${NAUT_WRAP} --gapplication-service
EOF
  APP_DIR="${XDG_DATA_HOME}/applications"
  mkdir -p "${APP_DIR}"
  if [[ -f /usr/share/applications/org.gnome.Nautilus.desktop ]]; then
    sed "s|^Exec=nautilus|Exec=${NAUT_WRAP}|g" /usr/share/applications/org.gnome.Nautilus.desktop > "${APP_DIR}/org.gnome.Nautilus.desktop"
  fi
  NAUT_STATUS="${DEV_NAUT_BIN} (via ${NAUT_WRAP})"
fi

# 5. Stage GeniusROS Desktop panel metadata so title shows "GeniusROS Desktop"
APP_DIR="${XDG_DATA_HOME}/applications"
mkdir -p "${APP_DIR}"
if [[ -f "${RUNTIME_ROOTFS}/usr/share/applications/gnome-ubuntu-panel.desktop" ]]; then
  cp -a "${RUNTIME_ROOTFS}/usr/share/applications/gnome-ubuntu-panel.desktop" "${APP_DIR}/"
fi

# 6. Provide an isolated writable dconf profile (shared by MDK shell and Control Center)
DCONF_PROFILE_FILE="${ISOLATED_HOME}/dconf-profile"
printf 'user-db:user\n' > "${DCONF_PROFILE_FILE}"

# 6b. Stage native GTK4/GTK3 window button CSS inside isolated MDK config only.
#     Use a single managed geniusros-window-buttons.css imported by gtk.css so Settings
#     updates never fight a stale static copy.
GTK4_CSS_SRC="${ROOT_DIR}/packages/geniusros-branding/usr/share/geniusros/gtk/traffic-lights-gtk4.css"
GTK3_CSS_SRC="${ROOT_DIR}/packages/geniusros-branding/usr/share/geniusros/gtk/traffic-lights-gtk3.css"
if [[ -f "${GTK4_CSS_SRC}" ]]; then
  mkdir -p "${XDG_CONFIG_HOME}/gtk-4.0"
  cp -f "${GTK4_CSS_SRC}" "${XDG_CONFIG_HOME}/gtk-4.0/geniusros-window-buttons.css"
  printf '@import url("geniusros-window-buttons.css");\n' > "${XDG_CONFIG_HOME}/gtk-4.0/gtk.css"
fi
if [[ -f "${GTK3_CSS_SRC}" ]]; then
  mkdir -p "${XDG_CONFIG_HOME}/gtk-3.0"
  cp -f "${GTK3_CSS_SRC}" "${XDG_CONFIG_HOME}/gtk-3.0/geniusros-window-buttons.css"
  printf '@import url("geniusros-window-buttons.css");\n' > "${XDG_CONFIG_HOME}/gtk-3.0/gtk.css"
fi

export GSETTINGS_SCHEMA_DIR="${SCHEMA_DIR}"
export DCONF_PROFILE="${DCONF_PROFILE_FILE}"
export XDG_CURRENT_DESKTOP="ubuntu:GNOME"

echo "=== Checking GSettings writability ==="
gsettings writable org.gnome.shell geniusros-panel-floating || true
gsettings writable org.gnome.shell.extensions.dash-to-dock geniusros-floating-dock || true

echo "=== Launching interactive GeniusROS MDK (Native Panel + Dock) ==="
echo "Host GNOME Shell: /usr/bin/gnome-shell --devkit --wayland --mode=ubuntu"
echo "Panel Overlay:    ${OVERLAY_SOURCE}"
echo "Loaded Dock Ext:  ${EXT_DIR}/ubuntu-dock@ubuntu.com"
echo "Control Center:   ${GCC_BIN} ubuntu"
echo "Nautilus:         ${NAUT_STATUS}"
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
  GSD_MK_PID=\"\"
  if [[ -n \"\${WAYLAND_DISPLAY}\" && -x /usr/libexec/gsd-media-keys ]]; then
    WAYLAND_DISPLAY=\"\${WAYLAND_DISPLAY}\" /usr/libexec/gsd-media-keys &
    GSD_MK_PID=\$!
    echo \"Started gsd-media-keys PID=\${GSD_MK_PID}\"
  fi
  if [[ -n \"\${WAYLAND_DISPLAY}\" && -x \"${GCC_BIN}\" ]]; then
    WAYLAND_DISPLAY=\"\${WAYLAND_DISPLAY}\" \"${GCC_BIN}\" ubuntu &
  fi
  wait \"\${SHELL_PID}\" || true
  if [[ -n \"\${GSD_MK_PID}\" ]]; then
    kill \"\${GSD_MK_PID}\" 2>/dev/null || true
  fi
" 2>&1 | tee "${LOG_FILE}"
