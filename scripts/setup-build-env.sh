#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROOT_DIR="${ROOT_DIR}/build/build-chroot"
LOG_FILE="${ROOT_DIR}/build/logs/setup-build-env.log"

mkdir -p "${ROOT_DIR}/build/logs" "${ROOT_DIR}/build/packages"

if [[ -d "${CHROOT_DIR}" ]]; then
  echo "Build chroot already exists at ${CHROOT_DIR}. Remove it first to recreate."
  exit 0
fi

echo "=== Creating isolated Ubuntu 26.04 (resolute) build chroot ===" | tee "${LOG_FILE}"
df -h "${ROOT_DIR}" | tee -a "${LOG_FILE}"

sudo mmdebstrap \
  --arch=amd64 \
  --variant=minbase \
  --components="main restricted universe multiverse" \
  --include="build-essential,debhelper,devscripts,quilt,fakeroot,dpkg-dev,ca-certificates,apt-utils" \
  resolute \
  "${CHROOT_DIR}" \
  "deb http://archive.ubuntu.com/ubuntu resolute main restricted universe multiverse" \
  "deb-src http://archive.ubuntu.com/ubuntu resolute main restricted universe multiverse" \
  "deb http://archive.ubuntu.com/ubuntu resolute-updates main restricted universe multiverse" \
  "deb-src http://archive.ubuntu.com/ubuntu resolute-updates main restricted universe multiverse" \
  "deb http://security.ubuntu.com/ubuntu resolute-security main restricted universe multiverse" \
  "deb-src http://security.ubuntu.com/ubuntu resolute-security main restricted universe multiverse" \
  2>&1 | tee -a "${LOG_FILE}"

echo "=== Build chroot ready ===" | tee -a "${LOG_FILE}"
df -h "${ROOT_DIR}" | tee -a "${LOG_FILE}"
