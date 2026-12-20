#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO_DIR="$ROOT_DIR/build/iso"
OUT_SUMS="$ISO_DIR/SHA256SUMS"
KEY_ID="${GENIUSROS_GPG_KEY:-}"

if [ ! -d "$ISO_DIR" ]; then
    echo "Error: ISO directory '$ISO_DIR' does not exist." >&2
    exit 1
fi

mapfile -t ISOS < <(find "$ISO_DIR" -maxdepth 1 -type f -name "GeniusROS-*.iso" | sort)
if [ "${#ISOS[@]}" -eq 0 ]; then
    echo "Error: No GeniusROS-*.iso found in '$ISO_DIR'." >&2
    exit 1
fi

(
    cd "$ISO_DIR"
    sha256sum "$(basename "${ISOS[0]}")" > SHA256SUMS.tmp
    for iso in "${ISOS[@]:1}"; do
        sha256sum "$(basename "$iso")" >> SHA256SUMS.tmp
    done
    mv SHA256SUMS.tmp "$OUT_SUMS"
    sha256sum -c "$OUT_SUMS"
)

if [ -n "$KEY_ID" ] && command -v gpg >/dev/null 2>&1; then
    gpg --batch --yes --armor --local-user "$KEY_ID" --detach-sign -o "$OUT_SUMS.asc" "$OUT_SUMS"
    gpg --verify "$OUT_SUMS.asc" "$OUT_SUMS"
    echo "Signed checksums: $OUT_SUMS.asc"
else
    echo "Generated checksums: $OUT_SUMS (set GENIUSROS_GPG_KEY to produce detached .asc signature)"
fi
