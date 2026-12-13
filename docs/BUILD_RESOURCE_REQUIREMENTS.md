# Build Resource Requirements

## Development Host Baseline (Observed)
- **OS:** Ubuntu 26.04.1 LTS (`resolute`) inside VirtualBox
- **Available Disk:** ~32 GB free on `/` (`/dev/sda2`: 59G total, 25G used, 32G avail)
- **RAM:** ~5.3 GiB total (~2.1 GiB available) + 4.0 GiB swap
- **Legacy ISO Reference:** `/home/rajashekhar/MyOS-Legacy/base-iso/ubuntu-26.04.1-desktop-amd64.iso` (6.1 GB, SHA256 verified `OK`)

## Estimated Peak Requirements (`mmdebstrap` + `squashfs` + `xorriso`)
- **Peak Disk:** ~8–10 GB (chroot rootfs ~4.5 GB + `squashfs` ~2.2 GB + ISO ~2.4 GB), fitting safely within the 32 GB free space if intermediate chroot is cleaned after `mksquashfs`.
- **Peak RAM:** ~2.0–3.0 GB (use `mksquashfs -mem 1500M` and `-processors 2` to avoid OOM/swap thrashing).
