# Phase 10 Checkpoint — Native Floating Top Panel

- **Status:** Completed and verified in both MDK and ISO interactive testing
- **Git Tag:** `phase-10-checkpoint`
- **Previous Checkpoint:** `phase-09.1-checkpoint` (Ubuntu Dock customization & behavior preserved)

## Final Verified Package Versions

| Package | Version |
|---|---|
| `gnome-shell` | `50.1-0ubuntu1.5+geniusros4` |
| `gnome-shell-common` | `50.1-0ubuntu1.5+geniusros4` |
| `gnome-shell-extension-prefs` | `50.1-0ubuntu1.5+geniusros4` |
| `gnome-control-center` | `1:50.3-0ubuntu0.3+geniusros9` |
| `gnome-control-center-data` | `1:50.3-0ubuntu0.3+geniusros9` |
| `gnome-control-center-faces` | `1:50.3-0ubuntu0.3+geniusros9` |
| `gnome-shell-ubuntu-extensions` | `50.26.04.8ubuntu+geniusros7` |
| `geniusros-branding` | `0.1.1-dev` |

Tracked in `manifests/resolved-packages.txt`.

## Preserved Working ISO

- Path: `build/iso/GeniusROS-runtime-test-amd64.iso` (1.7G, built 2026-12-14 14:54)
- Runtime rootfs audit: `PASS=45 WARNING=0 FAIL=0` (via `scripts/audit-runtime-rootfs.sh`)

## Tracked Native Patches & Scripts

- `patches/gnome-shell/geniusros-floating-panel.patch` (`data/org.gnome.shell.gschema.xml.in`, `js/ui/layout.js`, `js/ui/overview.js`, `js/ui/panel.js`)
- `patches/gnome-control-center/geniusros-desktop-panel.patch` (`panels/ubuntu/cc-ubuntu-panel.blp`, `panels/ubuntu/cc-ubuntu-panel.c`, `panels/ubuntu/gnome-ubuntu-panel.desktop.in`)
- `scripts/test-desktop-panel.sh` (MDK launcher with `G_RESOURCE_OVERLAYS`)
- `scripts/prepare-runtime-rootfs.sh` (fixed `.deb` filters for `gnome-shell-ubuntu-extensions_*+geniusros*.deb` and `! -name "gnome-control-center-dev_*"`, added `update-initramfs -u`, and added a post-install guard verifying all 4 GeniusROS packages)
- `scripts/audit-runtime-rootfs.sh` (added `geniusros-branding` and branding/theme path checks)

## Branding Package Exclusion Bug & Fix

- **Bug:** `scripts/prepare-runtime-rootfs.sh` used `! -name "*-dev_*"` to skip development header packages, which accidentally excluded `geniusros-branding_0.1.1-dev_all.deb` because its **version** ends in `-dev`. Meanwhile, `scripts/audit-runtime-rootfs.sh` did not check `geniusros-branding` or its assets, so the missing package passed silently.
- **Fix:** Narrowed the exclusion to `! -name "gnome-control-center-dev_*"`, ran `update-initramfs -u` after package installation so Plymouth is baked into `/boot/initrd.img`, added a post-install guard asserting `gnome-shell`, `gnome-control-center`, `gnome-shell-ubuntu-extensions`, and `geniusros-branding` are `install ok installed`, and expanded `scripts/audit-runtime-rootfs.sh` to verify all branding assets (now `PASS=45 WARNING=0 FAIL=0`).

Upstream `source/` remains clean and unmodified.

## Root Cause: `g_settings_delay()` on `self->gnome_shell_settings`

In upstream `panels/ubuntu/cc-ubuntu-panel.c` (`cc_ubuntu_panel_util_set_extension_enabled()`):

- `g_settings_delay (gnome_shell_settings)` is called when toggling GNOME Shell extensions.
- In GLib, `g_settings_delay()` **permanently** switches a `GSettings` instance into delayed-apply mode; calling `g_settings_apply()` flushes pending writes but does **not** restore immediate-apply mode.
- Because the Top Panel controls originally reused `self->gnome_shell_settings`, every subsequent `g_settings_bind` write, color picker change, sensitivity update, and reset was silently buffered in memory and never flushed to dconf or GNOME Shell.
- Dock controls continued working immediately because upstream creates a separate local `delayed_settings = g_settings_new (UBUNTU_DOCK_SCHEMA)` for delayed dock operations, leaving `self->dock_settings` in immediate-apply mode.

## Fix: Dedicated Immediate-Mode `GSettings` Instance

In `patches/gnome-control-center/geniusros-desktop-panel.patch` (`cc-ubuntu-panel.c`):

- Added a dedicated `GSettings *geniusros_panel_settings;` field to `CcUbuntuPanel`, instantiated with `g_settings_new_full (schema, NULL, NULL)` and cleaned up via `g_clear_object (&self->geniusros_panel_settings)` in `cc_ubuntu_panel_dispose()`.
- Bound all 18 `geniusros-panel-*` controls, color buttons, sensitivity helpers, and `geniusros_reset_panel_cb()` exclusively to `self->geniusros_panel_settings`.
- Kept `self->gnome_shell_settings` strictly for upstream extension toggling so `g_settings_delay()` can never affect panel writes.

## GResource Overlay Testing Mechanism

`scripts/test-desktop-panel.sh` enables testing native GNOME Shell JS changes in MDK without rebuilding `.deb` packages for every edit:

1. Stages `ubuntu-dock@ubuntu.com` from `build/runtime-rootfs` via `XDG_DATA_DIRS`.
2. Copies `source/gnome-shell/{js,data}` into an isolated temp directory, applies `patches/gnome-shell/*.patch` with `patch -p1 --fuzz=0`, and sets `G_RESOURCE_OVERLAYS` for `/org/gnome/shell/ui/panel.js`, `/org/gnome/shell/ui/layout.js`, and `/org/gnome/shell/ui/overview.js` (falling back to `gresource extract` from `build/runtime-rootfs/usr/lib/gnome-shell/libshell-18.so` if `source/gnome-shell/js/ui` is absent).
3. Compiles isolated GSettings schemas (including `99_geniusros-branding.gschema.override`) and provides a shared writable `DCONF_PROFILE` inside the same `dbus-run-session`.
4. Waits for the nested `WAYLAND_DISPLAY` socket before launching `build/runtime-rootfs/usr/bin/gnome-control-center ubuntu`.

## Additional Native GNOME Shell Fixes Preserved

- `js/ui/overview.js`: Replaced all 4 `Main.panel.style = ...` / `null` overwrites with `Main.panel.setGeniusTransitionDuration(...)` / `Main.panel._applyGeniusPanelStyle()`.
- `js/ui/panel.js`: Added `!important` to GeniusROS inline CSS rules so Yaru's `#panel` rules do not override custom styling; subtracted `marginH * 2` in `vfunc_get_preferred_width()` when floating.
- `js/ui/layout.js`: Used `untrackChrome(this.panelBox)` / `trackChrome(this.panelBox, { affectsStruts: !autohide, trackFullscreen: !autohide && !fsReveal })` + `_queueUpdateRegions()` instead of `removeChrome()`.

## All 18 Verified Panel Settings (`org.gnome.shell`)

| # | Key | Type | Default |
|---|---|---|---|
| 1 | `geniusros-panel-floating` | `b` | `true` |
| 2 | `geniusros-panel-height` | `i` | `32` |
| 3 | `geniusros-panel-position` | `s` | `'top'` |
| 4 | `geniusros-panel-margin-horizontal` | `i` | `10` |
| 5 | `geniusros-panel-margin-edge` | `i` | `6` |
| 6 | `geniusros-panel-corner-radius` | `i` | `12` |
| 7 | `geniusros-panel-custom-background` | `b` | `false` |
| 8 | `geniusros-panel-background-color` | `s` | `'rgb(19, 19, 19)'` |
| 9 | `geniusros-panel-background-opacity` | `d` | `0.78` |
| 10 | `geniusros-panel-border-width` | `i` | `1` |
| 11 | `geniusros-panel-border-color` | `s` | `'rgba(255, 255, 255, 0.16)'` |
| 12 | `geniusros-panel-shadow` | `b` | `true` |
| 13 | `geniusros-panel-autohide` | `b` | `false` |
| 14 | `geniusros-panel-edge-reveal` | `b` | `true` |
| 15 | `geniusros-panel-fullscreen-reveal` | `b` | `true` |
| 16 | `geniusros-panel-show-delay` | `i` | `200` |
| 17 | `geniusros-panel-hide-delay` | `i` | `250` |
| 18 | `geniusros-panel-animation-duration` | `i` | `180` |

## Preserved Dock Implementation

- `gnome-shell-ubuntu-extensions` remains at `50.26.04.8ubuntu+geniusros7` (Phase 09 / 09.1 floating dock, appearance, color pickers, hover animations, auto-hide/intellihide, fullscreen edge reveal, and independent reset buttons preserved).

## Process Note for Future Phases

For all future phases, implement and verify **one feature at a time** before proceeding to the next.
