#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM_DIR="${ROOT_DIR}/upstream"
SOURCE_DIR="${ROOT_DIR}/source"
CHECKSUM_FILE="${ROOT_DIR}/manifests/source-checksums.sha256"

mkdir -p "${UPSTREAM_DIR}" "${SOURCE_DIR}"

PACKAGES=(
  "gnome-shell=50.1-0ubuntu1.5"
  "gnome-shell-ubuntu-extensions=50.26.04.8ubuntu"
  "gnome-control-center=1:50.3-0ubuntu0.3"
  "nautilus=1:50.2.2-0ubuntu0.2"
  "casper=26.04.2"
  "gnome-software=50.0-1"
)

echo "=== Downloading upstream Ubuntu source packages into ${UPSTREAM_DIR} ==="
(
  cd "${UPSTREAM_DIR}"
  for pkg in "${PACKAGES[@]}"; do
    echo "--- Fetching ${pkg} ---"
    apt-get source --download-only "${pkg}"
  done
)

echo "=== Extracting source packages into ${SOURCE_DIR} ==="
for dsc in "${UPSTREAM_DIR}"/*.dsc; do
  base="$(basename "${dsc}" .dsc)"
  pkg_name="${base%%_*}"
  target="${SOURCE_DIR}/${pkg_name}"
  if [[ -d "${target}" ]]; then
    echo "Removing existing ${target}"
    rm -rf "${target}"
  fi
  echo "--- Extracting ${base} -> ${target} ---"
  dpkg-source -x "${dsc}" "${target}"
done

echo "=== Recording SHA256 checksums ==="
(
  cd "${UPSTREAM_DIR}"
  sha256sum *.dsc *.tar.* > "${CHECKSUM_FILE}"
)

echo "=== Source acquisition complete ==="
du -sh "${UPSTREAM_DIR}" "${SOURCE_DIR}"
