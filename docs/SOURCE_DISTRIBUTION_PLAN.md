# Source Distribution Plan

To satisfy GPL-2.0, GPL-3.0, and LGPL-2.1 corresponding-source obligations:

1. **Modified Upstream Packages:** Every modified Debian package (`gnome-shell-ubuntu-extensions`, and `gnome-shell` if patched) is built with `dpkg-buildpackage` producing `.dsc`, `.orig.tar.*`, and `.debian.tar.*`.
2. **Patch Tracking:** All GeniusROS changes are stored as `quilt` patches in `patches/<package>/`.
3. **APT Source Repository:** The signed GeniusROS APT repository publishes both `deb` (binary) and `deb-src` (source) indices so any user can run `apt-get source <package>`.
4. **Release Artifacts:** Every ISO release is accompanied by a corresponding source archive/manifest for all GeniusROS-built packages.
