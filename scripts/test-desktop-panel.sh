#!/usr/bin/env bash
set -euo pipefail

# Monotonic, high-resolution timestamps (CLOCK_MONOTONIC via python3 when
# available; otherwise nanosecond wall clock as a fallback). Phase timings are
# printed when the desktop becomes ready, not when the interactive session ends.
mono_ns() {
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import time; print(time.monotonic_ns())'
  else
    date +%s%N
  fi
}
elapsed_ms() {
  local start_ns=$1 end_ns=$2
  echo $(( (end_ns - start_ns) / 1000000 ))
}
START_NS=$(mono_ns)
export START_NS
echo "=== GeniusROS MDK Startup Performance Test ==="
echo "Startup timestamp: $(date '+%H:%M:%S')"
echo ""

USE_DEV_GCC=false
USE_DEV_NAUTILUS=false
MEASURE_PERFORMANCE=false
GCC_BIN_OVERRIDE=""
for arg in "$@"; do
  case "${arg}" in
    --dev-gcc) USE_DEV_GCC=true ;;
    --dev-nautilus) USE_DEV_NAUTILUS=true ;;
    --measure-performance) MEASURE_PERFORMANCE=true ;;
    --gcc-bin=*) GCC_BIN_OVERRIDE="${arg#--gcc-bin=}" ;;
  esac
done
export MEASURE_PERFORMANCE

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
# Phase 19: dev GCC runs on the host in MDK, where ubuntu-drivers (used by
# the Hardware and Drivers page) may be absent. Expose runtime-rootfs tools
# first on PATH (plus its dist-packages for the UbuntuDrivers module) so
# detection exercises the real shipped binary.
export PATH="${RUNTIME_ROOTFS}/usr/bin:${PATH}"
export PYTHONPATH="${RUNTIME_ROOTFS}/usr/lib/python3/dist-packages${PYTHONPATH:+:${PYTHONPATH}}"
# Explicit binary (e.g. stock /usr/bin/gnome-control-center) for A/B baselines.
if [[ -n "${GCC_BIN_OVERRIDE}" ]]; then
  if [[ ! -x "${GCC_BIN_OVERRIDE}" ]]; then
    echo "ERROR: Control Center binary from --gcc-bin not executable: ${GCC_BIN_OVERRIDE}" >&2
    exit 1
  fi
  GCC_BIN="${GCC_BIN_OVERRIDE}"
fi
if [[ "${USE_DEV_NAUTILUS}" == "true" && ! -x "${DEV_NAUT_BIN}" ]]; then
  echo "ERROR: Incremental dev Nautilus not found at ${DEV_NAUT_BIN}. Run ./scripts/dev-build-nautilus.sh first." >&2
  exit 1
fi

# 1. Automatically detect WSL2
is_wsl2=false
if grep -q Microsoft /proc/version 2>/dev/null || [[ -n "${WSL_INTEROP}" ]]; then
  is_wsl2=true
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

# Fresh log for this run: preflight patch failures land here (the inner
# session tee appends), never left as a stale previous-run log.
: > "${LOG_FILE}"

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
# Full home isolation: without HOME redirected, components fall back to
# the host home (DING crashed looking for ~/Desktop on the host and the
# shell relaunched it every few seconds). XDG user directories live
# inside the isolated home; the host filesystem is never touched.
export HOME="${ISOLATED_HOME}"
export XDG_SESSION_TYPE="wayland"
mkdir -p "${HOME}/Desktop" "${HOME}/Documents" "${HOME}/Downloads" \
         "${HOME}/Music" "${HOME}/Pictures" "${HOME}/Videos" \
         "${HOME}/Public" "${HOME}/Templates" "${XDG_CONFIG_HOME}"
cat > "${XDG_CONFIG_HOME}/user-dirs.dirs" <<EOF
XDG_DESKTOP_DIR="${HOME}/Desktop"
XDG_DOCUMENTS_DIR="${HOME}/Documents"
XDG_DOWNLOAD_DIR="${HOME}/Downloads"
XDG_MUSIC_DIR="${HOME}/Music"
XDG_PICTURES_DIR="${HOME}/Pictures"
XDG_VIDEOS_DIR="${HOME}/Videos"
XDG_PUBLICSHARE_DIR="${HOME}/Public"
XDG_TEMPLATES_DIR="${HOME}/Templates"
EOF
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
  # Full-tree copy: patches may touch any directory (js/, data/, po/, ...).
  # A partial copy made the QS patch fail on po/POTFILES.in (Phase 19.1).
  cp -a "${ROOT_DIR}/source/gnome-shell/." "${PATCHED_GS}/"
  # Deterministic order: patches/gnome-shell/order.txt is the single
  # source of truth, shared with scripts/build-package.sh.
  SHELL_PATCHES=()
  if [[ -f "${ROOT_DIR}/patches/gnome-shell/order.txt" ]]; then
    while IFS= read -r patch_name; do
      [[ -z "${patch_name}" || "${patch_name}" == \#* ]] && continue
      SHELL_PATCHES+=("${ROOT_DIR}/patches/gnome-shell/${patch_name}")
    done < "${ROOT_DIR}/patches/gnome-shell/order.txt"
  else
    shopt -s nullglob
    SHELL_PATCHES=("${ROOT_DIR}/patches/gnome-shell"/*.patch)
    shopt -u nullglob
  fi
  for p in "${SHELL_PATCHES[@]}"; do
    echo "Applying shell patch: $(basename "${p}")" | tee -a "${LOG_FILE}"
    if ! patch -p1 --fuzz=0 -d "${PATCHED_GS}" < "${p}" >> "${LOG_FILE}" 2>&1; then
      echo "ERROR: shell patch failed: ${p} (details in ${LOG_FILE})" | tee -a "${LOG_FILE}" >&2
      exit 1
    fi
  done
  cp -f "${PATCHED_GS}/js/ui/panel.js" "${PATCHED_GS}/js/ui/layout.js" "${PATCHED_GS}/js/ui/overview.js" "${PATCHED_GS}/js/ui/quickSettings.js" "${PATCHED_GS}/js/ui/boxpointer.js" "${PATCHED_GS}/js/ui/messageTray.js" "${PATCHED_GS}/js/ui/messageList.js" "${PATCHED_GS}/js/ui/calendar.js" "${PATCHED_GS}/js/ui/dateMenu.js" "${PATCHED_GS}/js/ui/appDisplay.js" "${PATCHED_GS}/js/ui/overviewControls.js" "${PATCHED_GS}/js/ui/search.js" "${PATCHED_GS}/js/ui/swipeTracker.js" "${PATCHED_GS}/js/ui/windowManager.js" "${PATCHED_GS}/js/ui/dash.js" "${OVERLAY_DIR}/"
  cp -f "${PATCHED_GS}/js/ui/status/gpuMode.js" "${OVERLAY_DIR}/gpuMode.js"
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
export G_RESOURCE_OVERLAYS="/org/gnome/shell/ui/panel.js=${OVERLAY_DIR}/panel.js:/org/gnome/shell/ui/layout.js=${OVERLAY_DIR}/layout.js:/org/gnome/shell/ui/overview.js=${OVERLAY_DIR}/overview.js:/org/gnome/shell/ui/quickSettings.js=${OVERLAY_DIR}/quickSettings.js:/org/gnome/shell/ui/boxpointer.js=${OVERLAY_DIR}/boxpointer.js:/org/gnome/shell/ui/messageTray.js=${OVERLAY_DIR}/messageTray.js:/org/gnome/shell/ui/messageList.js=${OVERLAY_DIR}/messageList.js:/org/gnome/shell/ui/calendar.js=${OVERLAY_DIR}/calendar.js:/org/gnome/shell/ui/dateMenu.js=${OVERLAY_DIR}/dateMenu.js:/org/gnome/shell/ui/appDisplay.js=${OVERLAY_DIR}/appDisplay.js:/org/gnome/shell/ui/overviewControls.js=${OVERLAY_DIR}/overviewControls.js:/org/gnome/shell/ui/search.js=${OVERLAY_DIR}/search.js:/org/gnome/shell/ui/swipeTracker.js=${OVERLAY_DIR}/swipeTracker.js:/org/gnome/shell/ui/windowManager.js=${OVERLAY_DIR}/windowManager.js:/org/gnome/shell/ui/dash.js=${OVERLAY_DIR}/dash.js:/org/gnome/shell/ui/status/gpuMode.js=${OVERLAY_DIR}/gpuMode.js"

# 3. Build isolated GSettings schemas from runtime-rootfs + 99_ geniusros override
SCHEMA_HASH="${SCHEMA_DIR}/.schema-hash"
NEW_SCHEMA_HASH=$(find "${SCHEMA_DIR}" -name '*.xml' -o -name '*.override' -exec cat {} \; 2>/dev/null | md5sum | cut -d' ' -f1)
if [[ -f "${SCHEMA_HASH}" && "$(cat "${SCHEMA_HASH}")" == "${NEW_SCHEMA_HASH}" ]]; then
  echo "=== GSettings schemas cached, skipping recompilation ==="
else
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
if "geniusros-gpu-mode" not in dst_txt:
    keys = re.findall(r'    <key name="geniusros-gpu-mode"[^>]*>.*?</key>\n', src_txt, re.S)
    anchor = '    <child name="keybindings" schema="org.gnome.shell.keybindings"/>'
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
  echo "${NEW_SCHEMA_HASH}" > "${SCHEMA_HASH}"
glib-compile-schemas "${SCHEMA_DIR}"
fi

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

# 5b. Stage the GeniusROS Desktop icon shipped by geniusros-branding into the isolated
#     XDG data home, so the Control Center sidebar shows the real icon without installing
#     packages or touching the host's icon directories.
BRANDING_ICON_ROOT="${ROOT_DIR}/packages/geniusros-branding/usr/share/icons/hicolor"
if [[ -d "${BRANDING_ICON_ROOT}" ]]; then
  while IFS= read -r -d '' icon; do
    rel="${icon#${BRANDING_ICON_ROOT}/}"
    mkdir -p "${XDG_DATA_HOME}/icons/hicolor/$(dirname "${rel}")"
    cp -f "${icon}" "${XDG_DATA_HOME}/icons/hicolor/${rel}"
  done < <(find "${BRANDING_ICON_ROOT}" -type f -name '*.svg' -print0)
fi

# 5c. Stage Brave and GeniusROS App Center from the runtime rootfs into the
# isolated app directory with wrappers. Rootfs /usr/bin symlinks are absolute
# and cannot resolve from the host MDK session; wrappers point at rootfs files
# explicitly while keeping HOME/XDG isolated. No host browser is installed.
APP_DIR="${XDG_DATA_HOME}/applications"
MDK_BIN="${ISOLATED_HOME}/bin"
mkdir -p "${APP_DIR}" "${MDK_BIN}" "${ISOLATED_HOME}/empty-dbus" "${ISOLATED_HOME}/tmp" "${ISOLATED_HOME}/runtime"
cat > "${MDK_BIN}/brave-browser" <<EOF
#!/bin/sh
export HOME="${ISOLATED_HOME}"
export XDG_DATA_HOME="${XDG_DATA_HOME}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME}"
exec "${RUNTIME_ROOTFS}/opt/brave.com/brave/brave-browser" "\$@"
EOF
# Filtered plugin set: AppStream + dpkg work with local catalogue data;
# PackageKit and Snap are removed so no host package/snap daemon is reachable from MDK.
GS_PLUGINS="${ISOLATED_HOME}/gnome-software-plugins"
mkdir -p "${GS_PLUGINS}"
cp -a "${RUNTIME_ROOTFS}/usr/lib/x86_64-linux-gnu/gnome-software/plugins-23/." "${GS_PLUGINS}/"
rm -f "${GS_PLUGINS}/libgs_plugin_packagekit.so" "${GS_PLUGINS}/libgs_plugin_snap.so"
cat > "${MDK_BIN}/geniusros-app-center" <<EOF
#!/bin/sh
export HOME="${ISOLATED_HOME}"
export XDG_DATA_HOME="${XDG_DATA_HOME}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME}"
export LD_LIBRARY_PATH="${RUNTIME_ROOTFS}/usr/lib/x86_64-linux-gnu/gnome-software:${RUNTIME_ROOTFS}/usr/lib/x86_64-linux-gnu\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
# Private system bus: GNOME Software's plugin loader needs a bus connection
# but the host system bus must never be reachable from MDK (no host
# PackageKit/apt transactions). This bus has no services registered.
BUS_SOCK="${ISOLATED_HOME}/system-bus.sock"
BUS_PIDF="${ISOLATED_HOME}/system-bus.pid"
dbus-daemon --session --address="unix:path=\${BUS_SOCK}" --fork --print-pid=3 3>"\${BUS_PIDF}"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=\${BUS_SOCK}"
export GIO_USE_NETWORK_MONITOR=netlink
# gnome-software resolves plugins/resources through absolute /usr and /var
# paths. Map the rootfs copies read-only and keep the isolated HOME writable.
bwrap \
  --ro-bind / / \
  --dev /dev \
  --proc /proc \
  --bind "${ISOLATED_HOME}" "${ISOLATED_HOME}" \
  --setenv TMPDIR "${ISOLATED_HOME}/tmp" \
  --setenv XDG_RUNTIME_DIR "${ISOLATED_HOME}/runtime" \
  --ro-bind "${RUNTIME_ROOTFS}/usr" /usr \
  --ro-bind "${RUNTIME_ROOTFS}/var" /var \
  --bind "${GS_PLUGINS}" /usr/lib/x86_64-linux-gnu/gnome-software/plugins-23 \
  --setenv DBUS_SYSTEM_BUS_ADDRESS "\${DBUS_SYSTEM_BUS_ADDRESS}" \
  --setenv GIO_USE_NETWORK_MONITOR netlink \
  --setenv LD_LIBRARY_PATH "\${LD_LIBRARY_PATH}" \
  "${RUNTIME_ROOTFS}/usr/bin/gnome-software" "\$@"
RC=\$?
kill -9 "\$(cat "\${BUS_PIDF}")" 2>/dev/null || true
rm -f "\${BUS_SOCK}" "\${BUS_PIDF}"
exit \${RC}
EOF
chmod +x "${MDK_BIN}/brave-browser" "${MDK_BIN}/geniusros-app-center"
if [[ -f "${RUNTIME_ROOTFS}/usr/share/applications/brave-browser.desktop" ]]; then
  sed "s|^Exec=/usr/bin/brave-browser-stable|Exec=${MDK_BIN}/brave-browser|g" \
    "${RUNTIME_ROOTFS}/usr/share/applications/brave-browser.desktop" \
    > "${APP_DIR}/brave-browser.desktop"
fi
if [[ -f "${RUNTIME_ROOTFS}/usr/share/applications/org.gnome.Software.desktop" ]]; then
  # The upstream entry is DBusActivatable, but the isolated MDK session has
  # no org.gnome.Software.service file, so GIO would try D-Bus activation and
  # never fall back to Exec. Disable it so the rootfs wrapper is used.
  sed -e 's|^Name=Software$|Name=GeniusROS App Center|' \
      -e "s|^Exec=gnome-software|Exec=${MDK_BIN}/geniusros-app-center|g" \
      -e 's|^DBusActivatable=true$|DBusActivatable=false|' \
      "${RUNTIME_ROOTFS}/usr/share/applications/org.gnome.Software.desktop" \
      > "${APP_DIR}/org.gnome.Software.desktop"
fi
for icon in $(find "${RUNTIME_ROOTFS}/usr/share/icons/hicolor" -path '*/apps/brave-browser.*' 2>/dev/null); do
  rel="${icon#${RUNTIME_ROOTFS}/usr/share/icons/}"
  mkdir -p "${XDG_DATA_HOME}/icons/$(dirname "${rel}")"
  cp -f "${icon}" "${XDG_DATA_HOME}/icons/${rel}"
done
for icon in $(find "${RUNTIME_ROOTFS}/usr/share/icons/hicolor" -path '*/apps/org.gnome.Software.*' 2>/dev/null | head -3); do
  rel="${icon#${RUNTIME_ROOTFS}/usr/share/icons/}"
  mkdir -p "${XDG_DATA_HOME}/icons/$(dirname "${rel}")"
  cp -f "${icon}" "${XDG_DATA_HOME}/icons/${rel}"
done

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
echo "Host GNOME Shell: /usr/bin/gnome-shell --devkit --wayland --mode=ubuntu ${X11_OPTS}"
echo "Panel Overlay:    ${OVERLAY_SOURCE}"
echo "Loaded Dock Ext:  ${EXT_DIR}/ubuntu-dock@ubuntu.com"
echo "Control Center:   ${GCC_BIN} ubuntu"
echo "Nautilus:         ${NAUT_STATUS}"
echo "Schemas Dir:      ${SCHEMA_DIR}"
echo "Log file:         ${LOG_FILE}"

# Determine the correct gnome-shell binary before launching
GS_BIN="/usr/bin/gnome-shell"
if [[ "${is_wsl2}" == "true" ]]; then
  GS_BIN="${RUNTIME_ROOTFS}/usr/bin/gnome-shell"
  if [[ ! -x "${GS_BIN}" ]]; then
    echo "ERROR: Patched gnome-shell not found in runtime-rootfs" >&2
    exit 1
  fi
fi

export GS_BIN
export X11_OPTS
export XDG_RUNTIME_DIR
export GCC_BIN

PREP_END_NS=$(mono_ns)
export PREP_END_NS
echo "=== MDK environment preparation: $(elapsed_ms "${START_NS}" "${PREP_END_NS}") ms ==="

# Launch GNOME Shell and Control Center inside the same isolated D-Bus session
# Note: inner script uses single quotes to prevent outer-shell variable expansion
# All required variables are now exported above and inherited by the nested process
dbus-run-session -- bash -c '
  set -euo pipefail

  mono_ns() {
    if command -v python3 >/dev/null 2>&1; then
      python3 -c "import time; print(time.monotonic_ns())"
    else
      date +%s%N
    fi
  }
  elapsed_ms() {
    local start_ns=$1 end_ns=$2
    echo $(( (end_ns - start_ns) / 1000000 ))
  }
  rss_kb() {
    local pid=$1
    local line=""
    if [ -n "${pid:-}" ] && [ -r "/proc/${pid}/status" ]; then
      while IFS= read -r line; do
        case "$line" in
          VmRSS:*)
            set -- $line
            echo "$2"
            return 0
            ;;
        esac
      done < "/proc/${pid}/status"
    fi
    echo "n/a"
  }
  stop_cc() {
    local pid=$1
    local i=0
    local state=""
    [ -n "${pid:-}" ] || return 0
    kill "${pid}" 2>/dev/null || true
    while [ "${i}" -lt 60 ]; do
      if [ ! -e "/proc/${pid}/stat" ]; then
        return 0
      fi
      state=$(cut -d" " -f3 "/proc/${pid}/stat" 2>/dev/null || true)
      if [ -z "${state}" ] || [ "${state}" = "Z" ]; then
        wait "${pid}" 2>/dev/null || true
        return 0
      fi
      sleep 0.05
      i=$((i + 1))
    done
    kill -9 "${pid}" 2>/dev/null || true
    i=0
    while [ "${i}" -lt 40 ]; do
      if [ ! -e "/proc/${pid}/stat" ]; then
        return 0
      fi
      state=$(cut -d" " -f3 "/proc/${pid}/stat" 2>/dev/null || true)
      if [ -z "${state}" ] || [ "${state}" = "Z" ]; then
        wait "${pid}" 2>/dev/null || true
        return 0
      fi
      sleep 0.05
      i=$((i + 1))
    done
    return 0
  }
  proc_stats() {
    local pid=$1
    local line=""
    local state="?"
    local threads=0
    local rss=0
    if [ -n "${pid:-}" ] && [ -r "/proc/${pid}/status" ]; then
      while IFS= read -r line; do
        case "$line" in
          State:*)
            set -- $line
            state=${2:-?}
            ;;
          Threads:*)
            set -- $line
            threads=${2:-0}
            ;;
          VmRSS:*)
            set -- $line
            rss=${2:-0}
            ;;
        esac
      done < "/proc/${pid}/status"
    fi
    echo "${state} ${threads} ${rss}"
  }
  cc_responsive() {
    # Ready means the primary main loop dispatches our remote
    # activation (no-arg GApplication command line, answered only after
    # startup + window construction) — not merely stable RSS, and not
    # D-Bus Peer.Ping: Ping is answered by the connection thread even
    # while the main thread is blocked in a sync service call (the
    # upstream WWAN 25 s startup block looked "ready" in 378 ms to Ping).
    WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" timeout 5 "${GCC_BIN}" >/dev/null 2>&1
  }
  wait_cc_ready() {
    local pid=$1
    local start_ns=$2
    local timeout_s=${3:-15}
    local deadline=$((start_ns + timeout_s * 1000000000))
    local last_rss=-1
    local stable=0
    local stats=""
    local state=""
    local threads=0
    local rss=0
    while :; do
      if ! kill -0 "${pid}" 2>/dev/null; then
        return 1
      fi
      stats=$(proc_stats "${pid}")
      set -- $stats
      state=${1:-?}
      threads=${2:-0}
      rss=${3:-0}
      if [ "${state}" != "Z" ] && [ "${threads}" -ge 5 ] && [ "${rss}" -gt 0 ]; then
        if [ "${rss}" = "${last_rss}" ]; then
          stable=$((stable + 1))
        else
          stable=0
          last_rss=${rss}
        fi
        if [ "${stable}" -ge 3 ] && cc_responsive; then
          return 0
        fi
      else
        stable=0
        last_rss=${rss}
      fi
      if [ "$(mono_ns)" -ge "${deadline}" ]; then
        kill -0 "${pid}" 2>/dev/null
        return $?
      fi
      sleep 0.05
    done
  }

  # GS_BIN, X11_OPTS, XDG_RUNTIME_DIR, GCC_BIN, START_NS, PREP_END_NS and
  # MEASURE_PERFORMANCE are inherited from the outer script environment.

  # Snapshot existing Wayland socket inodes before launching the shell. The
  # nested compositor may reuse a name such as wayland-1, so a new name or a
  # changed inode identifies the socket created for this session.
  WL_SNAPSHOT="${XDG_RUNTIME_DIR}/.geniusros-before-wl.$$"
  : > "${WL_SNAPSHOT}"
  for cand in "${XDG_RUNTIME_DIR}"/wayland-[0-9]*; do
    if [ -S "${cand}" ]; then
      printf "%s %s\n" "${cand}" "$(stat -c %i "${cand}" 2>/dev/null || true)" >> "${WL_SNAPSHOT}"
    fi
  done

  # Launch GeniusROS GNOME Shell (patched or system depending on platform)
  T_SHELL_LAUNCH=$(mono_ns)
  ${GS_BIN} --devkit --wayland --mode=ubuntu ${X11_OPTS} &
  SHELL_PID=$!

  WAYLAND_DISPLAY=""
  if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    for i in $(seq 1 150); do
      for cand in "${XDG_RUNTIME_DIR}"/wayland-[0-9]*; do
        [ -S "${cand}" ] || continue
        inode=$(stat -c %i "${cand}" 2>/dev/null || true)
        [ -n "${inode}" ] || continue
        unchanged=0
        while read -r seen_path seen_inode; do
          if [ "${seen_path}" = "${cand}" ] && [ "${seen_inode}" = "${inode}" ]; then
            unchanged=1
            break
          fi
        done < "${WL_SNAPSHOT}"
        if [ "${unchanged}" -eq 0 ]; then
          WAYLAND_DISPLAY=$(basename "${cand}")
          break 2
        fi
      done
      [ -n "${WAYLAND_DISPLAY}" ] && break
      if ! kill -0 "${SHELL_PID}" 2>/dev/null; then
        break
      fi
      sleep 0.1
    done
  fi
  rm -f "${WL_SNAPSHOT}"
  T_WAYLAND_READY=$(mono_ns)

  # Abort immediately if GNOME Shell crashed during startup
  if ! kill -0 "${SHELL_PID}" 2>/dev/null; then
    echo "ERROR: GNOME Shell crashed before becoming ready" >&2
    exit 1
  fi

  echo "Using nested WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-none}"

  # Propagate the nested session env to D-Bus-activated services
  # (Nautilus via FileManager1, Settings): dbus-daemon fixes its
  # activation environment at launch, before the socket was known.
  # Without this, activated apps inherit an empty XDG_SESSION_TYPE
  # and no WAYLAND_DISPLAY (Nautilus: missing session type error).
  if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    export WAYLAND_DISPLAY
    dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY XDG_SESSION_TYPE 2>/dev/null || true
  fi

  echo "=== MDK phase timings at Wayland ready (ms, monotonic) ==="
  echo "environment_preparation_ms: $(elapsed_ms "${START_NS}" "${PREP_END_NS}")"
  echo "shell_launch_to_wayland_ms: $(elapsed_ms "${T_SHELL_LAUNCH}" "${T_WAYLAND_READY}")"
  echo "script_start_to_wayland_ms: $(elapsed_ms "${START_NS}" "${T_WAYLAND_READY}")"

  # Start gsd-media-keys if Wayland display is available and not already running
  GSD_MK_PID=""
  if [ -n "${WAYLAND_DISPLAY}" ] && [ -x /usr/libexec/gsd-media-keys ]; then
    WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" /usr/libexec/gsd-media-keys &
    GSD_MK_PID=$!
    echo "Started gsd-media-keys PID=${GSD_MK_PID}"
  fi

  # Launch Control Center (cold) in the same isolated D-Bus session and report
  # timing at desktop-ready, before settling into the interactive wait below.
  CC_PID=""
  if [ -n "${WAYLAND_DISPLAY}" ] && [ -x "${GCC_BIN}" ]; then
    T_CC_COLD_LAUNCH=$(mono_ns)
    WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" "${GCC_BIN}" ubuntu &
    CC_PID=$!
    if wait_cc_ready "${CC_PID}" "${T_CC_COLD_LAUNCH}" 35; then
      :
    else
      echo "WARN: Control Center readiness fallback (process alive check)"
    fi
    T_CC_COLD_READY=$(mono_ns)
    echo "=== MDK desktop-ready timings (ms, monotonic) ==="
    echo "control_center_cold_startup_ms: $(elapsed_ms "${T_CC_COLD_LAUNCH}" "${T_CC_COLD_READY}")"
    echo "desktop_ready_total_ms: $(elapsed_ms "${START_NS}" "${T_CC_COLD_READY}")"
    echo "control_center_cold_rss_kb: $(rss_kb "${CC_PID}")"
    echo "gnome_shell_rss_kb_at_ready: $(rss_kb "${SHELL_PID}")"
  fi

  if [ "${MEASURE_PERFORMANCE:-false}" = "true" ] && [ -n "${CC_PID}" ]; then
    echo "=== MDK performance measurement (monotonic) ==="
    stop_cc "${CC_PID}"
    CC_PID=""
    T_CC_WARM_LAUNCH=$(mono_ns)
    if [ -n "${GENIUSROS_STRACE:-}" ]; then
      # Optional profiling: strace the warm primary to split syscall
      # time from userspace construction during panel activations.
      WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" strace -f -tt -o "${GENIUSROS_STRACE}" "${GCC_BIN}" ubuntu &
    else
      WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" "${GCC_BIN}" ubuntu &
    fi
    CC_PID=$!
    wait_cc_ready "${CC_PID}" "${T_CC_WARM_LAUNCH}" 35 || true
    T_CC_WARM_READY=$(mono_ns)
    echo "control_center_warm_startup_ms: $(elapsed_ms "${T_CC_WARM_LAUNCH}" "${T_CC_WARM_READY}")"
    echo "control_center_warm_rss_kb: $(rss_kb "${CC_PID}")"
    echo "gnome_shell_rss_kb_warm: $(rss_kb "${SHELL_PID}")"
    sleep 2
    # Repeated activations, rotating panels so every sample constructs
    # the target panel (consecutive same-panel activations hit the
    # cc-window no-op shortcut and would only measure remote forwarding).
    for rep in 1 2 3 4 5; do
      for panel in multitasking mouse ubuntu; do
        T_ACT_START=$(mono_ns)
        WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" timeout 8 "${GCC_BIN}" "${panel}" >/dev/null 2>&1 || true
        T_ACT_END=$(mono_ns)
        echo "panel_activation_${panel}_rep${rep}_ms: $(elapsed_ms "${T_ACT_START}" "${T_ACT_END}")"
      done
      echo "panel_activation_rep${rep}_shell_rss_kb: $(rss_kb "${SHELL_PID}")"
      echo "panel_activation_rep${rep}_cc_rss_kb: $(rss_kb "${CC_PID}")"
    done
    echo "subpage_navigation_ms: not_automated_no_cli_atspi_proxy_only"
    for cycle in 1 2 3; do
      stop_cc "${CC_PID}"
      CC_PID=""
      T_CYCLE_LAUNCH=$(mono_ns)
      WAYLAND_DISPLAY="${WAYLAND_DISPLAY}" "${GCC_BIN}" ubuntu &
      CC_PID=$!
      wait_cc_ready "${CC_PID}" "${T_CYCLE_LAUNCH}" 35 || true
      T_CYCLE_READY=$(mono_ns)
      echo "warm_cycle_${cycle}_startup_ms: $(elapsed_ms "${T_CYCLE_LAUNCH}" "${T_CYCLE_READY}")"
      echo "warm_cycle_${cycle}_cc_rss_kb: $(rss_kb "${CC_PID}")"
      echo "warm_cycle_${cycle}_shell_rss_kb: $(rss_kb "${SHELL_PID}")"
    done
    echo "gnome_shell_rss_kb_after_cycles: $(rss_kb "${SHELL_PID}")"
    stop_cc "${CC_PID}"
    CC_PID=""
    if [ -n "${GSD_MK_PID}" ]; then
      stop_cc "${GSD_MK_PID}"
    fi
    stop_cc "${SHELL_PID}"
    echo "=== MDK performance measurement complete ==="
    exit 0
  fi

  wait "${SHELL_PID}"
  if [ -n "${GSD_MK_PID}" ]; then
    kill "${GSD_MK_PID}" 2>/dev/null || true
  fi
' 2>&1 | tee -a "${LOG_FILE}"

echo ""
echo "=== MDK phase timings above were measured at desktop-ready (monotonic). ==="
echo "=== Session duration is intentionally not reported as startup time. ==="