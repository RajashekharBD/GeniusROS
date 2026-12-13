# Source Modification Map

## 1. `gnome-shell-ubuntu-extensions`
- **Upstream Repository:** Ubuntu `gnome-shell-ubuntu-extensions` (`50.26.04.8ubuntu`)
- **Ubuntu Source Package:** `gnome-shell-ubuntu-extensions`
- **Relevant Source Modules:** `subprojects/dash-to-dock/` (dock layout, theming, auto-hide, preferences)
- **Build Dependencies:** `debhelper-compat`, `meson`, `ninja-build`, `gettext`, `sassc`, `libglib2.0-dev`
- **Binary Packages Produced:** `gnome-shell-ubuntu-extensions` (`50.26.04.8ubuntu+geniusros1`)
- **Integration Requirements:** Replaces stock `gnome-shell-ubuntu-extensions` cleanly; eliminates duplicate `rajos-dock` vs `ubuntu-dock`.
- **Testing Strategy:** Build `.deb` in isolated chroot, install in nested `gnome-shell --devkit --wayland` / VM session, verify dock + other 6 Ubuntu extensions.
- **Upstream Update Strategy:** Maintain `quilt` patch series in `patches/gnome-shell-ubuntu-extensions/`; rebase on new Ubuntu uploads and bump `+geniusros<N>`.
- **License Obligations:** GPL-2.0-or-later / GPL-3.0-or-later; preserve `debian/copyright` and publish corresponding source.

## 2. `gnome-shell` (Minimal Patches Only)
- **Upstream Repository:** GNOME `gnome-shell` / Ubuntu `gnome-shell` (`50.1-0ubuntu1.5`)
- **Ubuntu Source Package:** `gnome-shell`
- **Relevant Source Modules:** `js/ui/panel.js`, `data/theme/` (only if configuration/extensions cannot satisfy requirements)
- **Build Dependencies:** `apt-get build-dep gnome-shell` (meson, gjs, mutter, gtk4, libadwaita, etc.)
- **Binary Packages Produced:** `gnome-shell`, `gnome-shell-common` (`50.1-0ubuntu1.5+geniusros1`)
- **Integration Requirements:** Must remain ABI-compatible with stock `mutter` (`50.1-0ubuntu2.6`).
- **Testing Strategy:** Production `.deb` tested in isolated VM / nested Wayland session.
- **Upstream Update Strategy:** Minimal `quilt` patch series in `patches/gnome-shell/`; rebase on Ubuntu security updates.
- **License Obligations:** GPL-2.0-or-later; preserve `COPYING` and `debian/copyright`; publish corresponding source.
