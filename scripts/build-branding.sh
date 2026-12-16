#!/usr/bin/env bash
set -euo pipefail

# Build the geniusros-branding production .deb.
# 1. Regenerates every logo-derived variant (GRUB, Plymouth, pixmaps,
#    hicolor icons) from the authoritative Infinity SVGs in
#    packages/geniusros-branding/assets/logos/ via
#    assets/generate-assets.py.
# 2. Stages a copy of the package tree WITHOUT the source-only assets/
#    directory, so source SVGs and generator scripts never ship.
# 3. Builds build/packages/geniusros-branding/geniusros-branding_<ver>_all.deb
#    (version from DEBIAN/control) and verifies assets/ is absent.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_TREE="${ROOT_DIR}/packages/geniusros-branding"
OUT_DIR="${ROOT_DIR}/build/packages/geniusros-branding"
VERSION="$(sed -n 's/^Version: //p' "${PKG_TREE}/DEBIAN/control" | head -1)"

if [[ -z "${VERSION}" ]]; then
  echo "ERROR: could not read Version from ${PKG_TREE}/DEBIAN/control" >&2
  exit 1
fi

echo "=== Generating branding variants from Infinity sources ==="
python3 "${PKG_TREE}/assets/generate-assets.py"

STAGE_DIR="$(mktemp -d /tmp/geniusros-branding-stage-XXXXXX)"
trap 'rm -rf "${STAGE_DIR}"' EXIT
cp -a "${PKG_TREE}/." "${STAGE_DIR}/"
rm -rf "${STAGE_DIR}/assets"

mkdir -p "${OUT_DIR}"
OUT_DEB="${OUT_DIR}/geniusros-branding_${VERSION}_all.deb"
echo "=== Building ${OUT_DEB} ==="
dpkg-deb --build "${STAGE_DIR}" "${OUT_DEB}"

if dpkg-deb -c "${OUT_DEB}" | grep -qE '/assets/'; then
  echo "ERROR: source-only assets/ leaked into the production package" >&2
  exit 1
fi
echo "OK: no assets/ content in package; version ${VERSION}"
dpkg-deb -f "${OUT_DEB}" Package Version Architecture
