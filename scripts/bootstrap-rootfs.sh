#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="${ROOT_DIR}/manifests/minimal-packages.json"
ROOTFS_DIR="${ROOT_DIR}/build/rootfs"
LOG_FILE="${ROOT_DIR}/build/bootstrap-rootfs.log"
RESOLVED_FILE="${ROOT_DIR}/manifests/resolved-packages.txt"

mkdir -p "${ROOT_DIR}/build"
rm -rf "${ROOTFS_DIR}"

echo "=== Host Storage Before Build ===" | tee "${LOG_FILE}"
df -h "${ROOT_DIR}" | tee -a "${LOG_FILE}"

PACKAGES="$(python3 -c '
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
pkgs = []
for tiers in data["categories"].values():
    for tier in ("REQUIRED", "RECOMMENDED"):
        pkgs.extend(tiers.get(tier, []))
print(",".join(pkgs))
' "${MANIFEST}")"

echo "=== Bootstrapping Ubuntu 26.04 (resolute) amd64 into ${ROOTFS_DIR} ===" | tee -a "${LOG_FILE}"

sudo mmdebstrap \
  --arch=amd64 \
  --variant=minbase \
  --components="main restricted universe multiverse" \
  --include="${PACKAGES}" \
  --dpkgopt="path-exclude=/usr/share/man/*" \
  --dpkgopt="path-include=/usr/share/doc/*/copyright" \
  --customize-hook='chroot "$1" dpkg-query -W -f="\${Package}\t\${Version}\n"' \
  resolute \
  "${ROOTFS_DIR}" \
  "deb http://archive.ubuntu.com/ubuntu resolute main restricted universe multiverse" \
  "deb http://archive.ubuntu.com/ubuntu resolute-updates main restricted universe multiverse" \
  "deb http://security.ubuntu.com/ubuntu resolute-security main restricted universe multiverse" \
  2>&1 | tee -a "${LOG_FILE}"

sudo chroot "${ROOTFS_DIR}" dpkg-query -W -f='${Package}\t${Version}\n' | sort > "${RESOLVED_FILE}"

echo "=== Host Storage After Build ===" | tee -a "${LOG_FILE}"
df -h "${ROOT_DIR}" | tee -a "${LOG_FILE}"
echo "=== Bootstrap Complete ===" | tee -a "${LOG_FILE}"
