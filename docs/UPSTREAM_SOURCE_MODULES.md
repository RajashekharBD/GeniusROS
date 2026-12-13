# Upstream Source Modules & Metadata

All four source packages were acquired from official Ubuntu `resolute-updates/main` repositories, matching the exact versions installed in `build/rootfs/`:

| Source Package | Version | Origin | Upstream Archive Size | Extracted Size |
| :--- | :--- | :--- | :--- | :--- |
| `gnome-shell` | `50.1-0ubuntu1.5` | `resolute-updates/main` | ~2.5 MB | `source/gnome-shell/` |
| `gnome-shell-ubuntu-extensions` | `50.26.04.8ubuntu` | `resolute-updates/main` | ~696 KB | `source/gnome-shell-ubuntu-extensions/` |
| `gnome-control-center` | `1:50.3-0ubuntu0.3` | `resolute-updates/main` | ~7.2 MB | `source/gnome-control-center/` |
| `nautilus` | `1:50.2.2-0ubuntu0.2` | `resolute-updates/main` | ~3.6 MB | `source/nautilus/` |

**Total Disk Consumption:** `14M` in `upstream/`, `137M` in `source/`.

## Target Source Modules

- **Ubuntu Dock:** `source/gnome-shell-ubuntu-extensions/subprojects/dash-to-dock/` (`docking.js`, `theming.js`, `appIcons.js`, `prefs.js`, `_stylesheet.scss`, `schemas/`)
- **GNOME Top Panel:** `source/gnome-shell/js/ui/panel.js`, `source/gnome-shell/data/theme/`
- **Quick Settings:** `source/gnome-shell/js/ui/quickSettings.js`, `source/gnome-shell/js/ui/status/`
- **Notifications:** `source/gnome-shell/js/ui/messageTray.js`, `source/gnome-shell/js/ui/calendar.js`
- **Application Overview:** `source/gnome-shell/js/ui/overview.js`, `source/gnome-shell/js/ui/appDisplay.js`, `source/gnome-shell/js/ui/dash.js`
- **Keyboard Shortcuts:** `source/gnome-shell/js/ui/windowManager.js`, `source/gnome-shell/data/50-gnome-shell-system.xml`
- **GNOME Control Center:** `source/gnome-control-center/panels/` (e.g., `display/`, `power/`, `ubuntu/`, `sound/`, `network/`), `source/gnome-control-center/shell/`
- **Nautilus Appearance:** `source/nautilus/src/nautilus-window.c`, `source/nautilus/src/nautilus-files-view.c`, `source/nautilus/src/resources/style.css`
