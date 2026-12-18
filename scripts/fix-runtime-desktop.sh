#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME_ROOTFS="${ROOT_DIR}/build/runtime-rootfs"
LOG_FILE="${ROOT_DIR}/build/logs/fix-runtime-desktop.log"
LOCK_FILE="${ROOT_DIR}/build/build.lock"

if [[ ! -d "${RUNTIME_ROOTFS}" ]]; then
  echo "ERROR: ${RUNTIME_ROOTFS} not found." >&2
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

sudo mount --bind /dev "${RUNTIME_ROOTFS}/dev"
sudo mount -t devpts devpts "${RUNTIME_ROOTFS}/dev/pts" -o gid=5,mode=620
sudo mount -t proc proc "${RUNTIME_ROOTFS}/proc"
sudo mount -t sysfs sysfs "${RUNTIME_ROOTFS}/sys"

echo "=== Configuring GeniusROS App Center repository classification ===" | tee -a "${LOG_FILE}"
sudo tee "${RUNTIME_ROOTFS}/usr/share/glib-2.0/schemas/10_gnome-software.gschema.override" >/dev/null <<'EOF'
[org.gnome.software]
official-repos=['ubuntu-*', 'geniusros-*']
free-repos=['ubuntu-*-main', 'ubuntu-*-universe', 'geniusros-*']
free-repos-url='https://www.ubuntu.com/about/about-ubuntu/licensing'
review-server=''
EOF

echo "=== Installing missing GNOME, Casper, Plymouth, and Fingerprint packages ===" | tee "${LOG_FILE}"
sudo chroot "${RUNTIME_ROOTFS}" env \
  LANG=C.UTF-8 \
  LC_ALL=C.UTF-8 \
  DEBIAN_FRONTEND=noninteractive \
  bash -c "
    set -euo pipefail
    # Brave: official stable DEB repository, repository-specific signing key
    # and Signed-By binding (per https://brave.com/linux/). No sandbox changes.
    apt-get install -y curl ca-certificates
    curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg \
      https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
    curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources \
      https://brave-browser-apt-release.s3.brave.com/brave-browser.sources
    grep -q '^Signed-By: /usr/share/keyrings/brave-browser-archive-keyring.gpg$' \
      /etc/apt/sources.list.d/brave-browser-release.sources
    apt-get update
    apt-get install -y brave-browser
    for browser in firefox firefox-esr chromium chromium-browser google-chrome-stable; do
      if dpkg-query -W -f='\${Status}' \"\${browser}\" 2>/dev/null | grep -q '^install ok installed\$'; then
        apt-get purge -y \"\${browser}\"
      fi
    done
    apt-get install -y \
      gnome-menus gir1.2-gmenu-3.0 \
      yaru-theme-gtk yaru-theme-icon \
      plymouth-label kbd console-setup \
      fprintd libpam-fprintd
    mkdir -p /var/crash
    chmod 1777 /var/crash
    glib-compile-schemas /usr/share/glib-2.0/schemas/
    update-initramfs -u -k all
    apt-get check
    dpkg --audit
  " </dev/null 2>&1 | tee -a "${LOG_FILE}"

# Brave is the only default browser when it is provisioned in the runtime.
# Capability-gated: never rewrites defaults to a browser that is not installed.
if sudo chroot "${RUNTIME_ROOTFS}" test -x /usr/bin/brave-browser; then
  echo "=== Setting Brave as default browser ===" | tee -a "${LOG_FILE}"
  sudo chroot "${RUNTIME_ROOTFS}" bash -c "
    set -euo pipefail
    update-alternatives --set x-www-browser /usr/bin/brave-browser-stable
    update-alternatives --set gnome-www-browser /usr/bin/brave-browser-stable
    mkdir -p /etc/skel/.config
    for mime_file in /etc/skel/.config/mimeapps.list /usr/share/applications/mimeapps.list; do
      printf '%s\n' \
        '[Default Applications]' \
        'text/html=brave-browser.desktop' \
        'x-scheme-handler/http=brave-browser.desktop' \
        'x-scheme-handler/https=brave-browser.desktop' \
        'x-scheme-handler/chrome=brave-browser.desktop' \
        > \"\${mime_file}\"
    done
  " </dev/null 2>&1 | tee -a "${LOG_FILE}"
else
  echo "=== Brave not present: default browser configuration skipped ===" | tee -a "${LOG_FILE}"
fi

cleanup_mounts
echo "=== Desktop & Casper runtime fix complete ===" | tee -a "${LOG_FILE}"
