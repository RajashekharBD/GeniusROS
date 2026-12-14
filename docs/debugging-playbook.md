# GeniusROS Debugging Playbook

Fast, evidence-based isolation steps derived from Phases 09, 09.1, and 10.

## Rule 1: Run the Differential Test First
When a Control Center control changes visually in Settings but nothing happens on the desktop:
1. **Test A (Shell side):** Inside the MDK `dbus-run-session`, change the key directly with `gsettings set <schema> <key> <value>`.
   - If the desktop updates -> Shell rendering/signals work. The bug is on the Control Center write path.
   - If the desktop does not update -> The bug is in Shell signals, CSS overrides, layout allocation, or overlay loading.
2. **Test B (Control Center side):** Read the key back with `gsettings get <schema> <key>` from the exact same `DBUS_SESSION_BUS_ADDRESS`, `GSETTINGS_SCHEMA_DIR`, and `DCONF_PROFILE` after changing the UI widget.

## Rule 2: Common Root Causes & Exact Checks

| Symptom | Most Likely Cause (Project Evidence) | Fast Check |
|---|---|---|
| Control Center widget shows new value, desktop ignores it, `gsettings set` works | `GSettings` instance stuck in delayed-apply mode (`g_settings_delay` in `cc-ubuntu-panel.c:687`) | Verify the bound `GSettings *` pointer is dedicated and never passed to `g_settings_delay()` |
| Settings opens host Ubuntu Desktop panel instead of GeniusROS Desktop | D-Bus activation launched host `/usr/bin/gnome-control-center` (`27a8fde`) | Verify `XDG_DATA_HOME/dbus-1/services/org.gnome.Settings.service` points to `build/runtime-rootfs` |
| Panel style works at startup, vanishes after opening Overview | Upstream `overview.js` assigned `Main.panel.style = null` (`d39ec0b`) | `grep -n "\.style =" source/gnome-shell/js/ui/*.js` |
| Background color / shadow CSS ignored | Yaru CSS uses `!important` (`d39ec0b`) | Check computed `St.ThemeNode` and add `!important` to inline style declarations |
| Floating panel overflows screen width | `vfunc_get_preferred_width()` ignored horizontal margins (`d39ec0b`) | Check `panel.width` vs `primaryMonitor.width - marginH * 2` |
| Panel disappears or allocates `-Infinityx-Infinity` | `removeChrome()` unparented `panelBox` (`2d05fdf`) | Use `untrackChrome()` + `trackChrome()` + `_queueUpdateRegions()` |
| Animations snap instantly in MDK | `St.Settings.get().enable_animations` is false in devkit (`ff9e9be`) | Read `org.gnome.desktop.interface` `enable-animations` and pass `animationRequired: true` |
| `patch` fails with `malformed patch` | Hand-edited unified diff hunk count (`bc8dd12`) | Regenerate with `git diff --no-color` from clean `source/` copy; verify `patch -p1 --fuzz=0` |
| Wrong `.deb` installed in `runtime-rootfs` | Loose glob (`*+geniusros*.deb`) or `*-dev_*` matching version `-dev` (`487564d`, `3123aac`) | Scope globs to `<pkg>_*+geniusros*.deb` and exclude only `gnome-control-center-dev_*` |
| Duplicate `ShellGlobal` GType error | Mixing staged `libgnome-shell.so` with host libraries (`3a07fcc` -> `ac7afc0`) | Use host `gnome-shell --devkit` with `G_RESOURCE_OVERLAYS` for JS only |
| `St-CRITICAL ... not in the stage` on `DashToDock` | Startup construction before monitor/stage attach (`test-desktop-panel.log`) | Check timestamp: benign if confined to startup before `GNOME Shell started` |

## Rule 3: Avoid Low-Signal Tools
- Do not build AT-SPI UI automation scripts inside MDK (`xdg-desktop-portal` stalls on `org.freedesktop.secrets`).
- Do not rely on unprivileged `org.gnome.Shell.Screenshot.Screenshot` via D-Bus (returns `AccessDenied`).
- Do not rebuild Debian packages for iterative JS edits — test with `G_RESOURCE_OVERLAYS` in `scripts/test-desktop-panel.sh` first.

## Rule 4: Build & Runtime Verification Checks
- Always verify patch hygiene: `patch -p1 --fuzz=0` against a fresh copy of `source/<pkg>`.
- Always verify installed versions via `dpkg-query --admindir=build/runtime-rootfs/var/lib/dpkg -W` (no `sudo chroot` needed).
- Always run `./scripts/audit-runtime-rootfs.sh` before building an ISO (target: `FAIL=0`, including `geniusros-branding`).
