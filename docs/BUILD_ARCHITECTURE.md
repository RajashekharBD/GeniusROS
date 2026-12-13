# Build Architecture

## 1. Isolated Build Environment
- Builds run inside clean `sbuild` / `pbuilder` / `debootstrap` chroots targeting **Ubuntu 26.04 (`resolute`)**, never on the host filesystem.
- Host packages and `/etc` remain untouched.

## 2. Version-Pinned Upstream Sources & Patch Series
- Upstream sources are fetched via `apt-get source` (pinned to exact `resolute` versions) into `build/src/` (gitignored).
- GeniusROS modifications are maintained as `quilt` patch series in `patches/<source-pkg>/`.

## 3. Reproducible Debian Packaging & Signed APT Repo
- `dpkg-buildpackage` builds `.deb` and `.dsc` artifacts deterministically (`SOURCE_DATE_EPOCH`).
- Artifacts are published to a local/CI signed APT repository (`reprepro` + GPG key, private key gitignored).
- `/etc/apt/preferences.d/` uses **package-specific** pinning for modified GeniusROS packages only (no blanket repository pinning).

## 4. Minimal Ubuntu Image Generation
- Base rootfs built via `debootstrap` / `mmdebstrap` (`resolute` minimal).
- Install `geniusros-*` meta-packages + signed GeniusROS APT repo.
- Generate bootable ISO (UEFI + BIOS, Casper live session, Calamares installer).
