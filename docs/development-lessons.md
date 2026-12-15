# GeniusROS Development Lessons (Phases 09, 09.1, and 10)

Retrospective based strictly on repository commits, tracked patches, and verified MDK/ISO runtime evidence.

## 1. Major Issues Encountered & Why Earlier Fixes Failed

### A. Control Center delayed-apply bug (`g_settings_delay` on `gnome_shell_settings`) — Phase 10
- **Symptom (confirmed):** Control Center showed `Panel Position = Bottom` and `Panel Height = 42`, yet the panel remained at Top with unchanged height while floating styling (schema defaults) was visible and Dock changes worked immediately.
- **Root cause (confirmed):** In upstream `source/gnome-control-center/panels/ubuntu/cc-ubuntu-panel.c:677–746`, `cc_ubuntu_panel_util_set_extension_enabled()` calls `g_settings_delay(gnome_shell_settings)`. In GLib, `g_settings_delay()` permanently puts that `GSettings` instance into delayed-apply mode; calling `g_settings_apply()` does **not** return it to immediate mode. Every subsequent `g_settings_bind` write, color picker change, and `g_settings_reset()` on `self->gnome_shell_settings` was silently buffered in memory.
- **Why earlier fixes failed:** Earlier iterations checked schema keys, CSS rules, `G_RESOURCE_OVERLAYS`, and verified via `gdb` that all 16 `g_settings_bind*` calls executed cleanly — all true, yet bound to a permanently delayed `GSettings` instance.
- **How discovered:** Differential test in MDK (`task-676`) proved `gsettings set org.gnome.shell geniusros-panel-position bottom` moved `panelBox` immediately (`box=1280x40@0,760`), isolating the bug to Control Center's `self->gnome_shell_settings` versus `self->dock_settings`. Upstream's dock code (`cc-ubuntu-panel.c:853`) avoids delaying `self->dock_settings` by creating a temporary `delayed_settings = g_settings_new(UBUNTU_DOCK_SCHEMA)`.
- **Fix (commit `487564d`):** Added dedicated immediate-mode `GSettings *geniusros_panel_settings` in `patches/gnome-control-center/geniusros-desktop-panel.patch` and switched all 18 `geniusros-panel-*` bindings, callbacks, and `geniusros_reset_panel_cb()` to it.

### B. `overview.js` wiped inline `Main.panel.style` — Phase 10
- **Root cause (confirmed):** `source/gnome-shell/js/ui/overview.js` assigned `Main.panel.style = 'transition-duration: ...'` and `Main.panel.style = null` at 4 sites, wiping GeniusROS inline styles on startup and overview transitions.
- **Fix (commit `d39ec0b`):** Guarded all 4 sites with `Main.panel.setGeniusTransitionDuration(duration)` and `Main.panel._applyGeniusPanelStyle()`.

### C. Yaru theme `!important` overrides & floating width overflow — Phase 10
- **Root cause (confirmed):** Ubuntu's Yaru stylesheet enforces `#panel { background-color: #131313 !important; box-shadow: none !important; }`, overriding non-`!important` inline styles. Separately, `Panel.vfunc_get_preferred_width()` returned full `primaryMonitor.width` regardless of horizontal margins.
- **Fix (commit `d39ec0b`):** Emitted `!important` on GeniusROS inline CSS properties in `js/ui/panel.js` and subtracted `marginH * 2` in `vfunc_get_preferred_width()` when `geniusros-panel-floating` is true.

### D. `removeChrome()` unparented `panelBox` — Phase 10
- **Root cause (confirmed):** Calling `removeChrome(this.panelBox)` in `layout.js` unparented `panelBox`, producing invalid geometry (`-Infinityx-Infinity`).
- **Fix (commit `2d05fdf`):** Replaced with `untrackChrome(this.panelBox)` / `trackChrome(this.panelBox, { affectsStruts: !autohide, trackFullscreen: !autohide && !fsReveal })` followed by `_updateBoxes()`, `_updatePanelBarrier()`, and `_queueUpdateRegions()`.

### E. Dock hover animations inhibited in MDK — Phase 09
- **Root cause (confirmed, commit `ff9e9be`):** In devkit/remote-access sessions, `St.Settings.get().enable_animations` evaluates false even when the user's accessibility preference `org.gnome.desktop.interface` `enable-animations` is true, and `ease()` skips animations unless `animationRequired: true` is passed.
- **Fix (commit `ff9e9be`):** Read `enable-animations` from `new Gio.Settings({schema_id: 'org.gnome.desktop.interface'})` and pass `animationRequired: true` to `icon.ease(...)` in `subprojects/dash-to-dock/appIcons.js`. Same pattern reused in `panel.js` (`_getGeniusAnimDuration`, `_showGeniusPanel`, `_hideGeniusPanel`).

### F. Missing template/binding hooks & Control Center D-Bus activation — Phase 09
- **Issues (confirmed):**
  - Missing `gtk_widget_class_bind_template_child` calls (fixed in `b5d11fb`) and missing `g_settings_bind` / reset signal wiring (fixed in `6a428bc`).
  - `org.gnome.Settings` D-Bus activation launched host Control Center instead of `build/runtime-rootfs/usr/bin/gnome-control-center` (fixed in `27a8fde`).
  - Non-writable/unisolated dconf profile prevented persistence across processes (fixed in `6dfabc9`).
  - Launching Control Center before the nested `WAYLAND_DISPLAY` socket appeared caused it to miss the MDK display (fixed in `71feaa7`).

### G. Manually edited unified diff hunk count — Phase 09
- **Root cause (confirmed, commit `bc8dd12`):** Commit `1036572` produced a malformed `geniusros-dock-customization.patch` at line 55 (`+ mode: Clutter.AnimationMode.EASE_OUT_QUAD,`).
- **Fix:** Regenerated patches from a clean temporary upstream copy using `git diff --no-color`, verified with `patch -p1 --fuzz=0`.

### H. Cross-package artifact contamination & branding exclusion bug — Phase 10
- **Bug 1 (confirmed, commit `487564d`):** A stray `gnome-control-center-dev_50.3-0ubuntu0.3+geniusros1_all.deb` inside `build/packages/gnome-shell-ubuntu-extensions/` matched `-name "*+geniusros*.deb"` and had a higher epoch (`1:50.3`) than `gnome-shell-ubuntu-extensions` (`50.26.04.8ubuntu+geniusros7`), causing `prepare-runtime-rootfs.sh` to install the wrong package and downgrade the Dock to stock. Fixed by matching `gnome-shell-ubuntu-extensions_*+geniusros*.deb`.
- **Bug 2 (confirmed, commit `3123aac`):** `prepare-runtime-rootfs.sh` used `! -name "*-dev_*"` to exclude dev headers, which accidentally excluded `geniusros-branding_0.1.1-dev_all.deb` because its **version** ends in `-dev`. `audit-runtime-rootfs.sh` did not check `geniusros-branding` or its assets, so `PASS=37 WARNING=0 FAIL=0` masked the loss. Fixed with `! -name "gnome-control-center-dev_*"`, `update-initramfs -u`, a post-install check for all 4 GeniusROS packages, and expanded audit checks (`PASS=45 WARNING=0 FAIL=0`).

### I. St-CRITICAL Dock warnings in MDK startup — Phase 10 (Observation)
- **Observed (confirmed from `build/logs/test-desktop-panel.log`):** Repeated `st_widget_get_theme_node called on the widget [...] which is not in the stage` warnings for `DashToDock` fired at a single timestamp (`13:57:05.744`) between `Added virtual monitor Meta-0` (`13:57:04.071`) and `GNOME Shell started` (`13:57:06.694`), with zero occurrences during the subsequent 2-minute interactive session. Not caused by Phase 10 panel patches.

### J. Duplicate `ShellGlobal` GType load — Earlier MDK attempt
- **Confirmed (commit `3a07fcc`, later replaced by `G_RESOURCE_OVERLAYS` in `ac7afc0`):** Mixing staged `runtime-rootfs` `libgnome-shell.so` with host libraries triggered duplicate `ShellGlobal` GType registration. Using host `/usr/bin/gnome-shell --devkit` with GLib's `G_RESOURCE_OVERLAYS` for pure JS files avoids mixing C libraries or GI namespaces.

### K. Floating Launcher Architectural Review — Phases 13.1 & 13.2
Repeated isolated patches hit five distinct bugs that all trace back to bypassing upstream GNOME Shell patterns:
1. **App object normalization (`02f52b5`):** `Shell.AppSystem.get_installed()` can yield `Gio.DesktopAppInfo` instead of `Shell.App`, causing `TypeError: app.create_icon_texture is not a function`. Always normalize via `appSys.lookup_app(id)` or reuse native `AppDisplay` / `AppIcon`.
2. **Grid layout manager (`64b3908`):** Placing `Clutter.FlowLayout` inside a vertical `St.BoxLayout` inside `St.ScrollView` gave it no width constraint before height-for-width negotiation, collapsing rows and overlapping icons. Use explicit `St.BoxLayout` rows (or `Clutter.GridLayout`) with fixed cell width and `Pango.EllipsizeMode.END` labels.
3. **`Overview._shown` leak & Dock button re-entrancy (`2a07125`):** Intercepting `ControlsState.APP_GRID` *after* `this._shown = true;` in `Overview.show()` left `this._shown` permanently `true`, silently blocking every later `Main.overview.show(APP_GRID)`. Separately, mutating `dash.showAppsButton.checked` re-entered Ubuntu Dock's `notify::checked` handler (`docking.js:2538–2558`), and cancelled `ease()` `onComplete` callbacks lacked a generation token. Fixed with pre-`_shown` interception, a 4-state FSM (`CLOSED`/`OPENING`/`OPEN`/`CLOSING`), monotonic `transitionToken`, and `_syncGeniusShowAppsButton()` guarded by `_geniusSyncingShowApps`.
4. **Actor rebuild churn (`2dd1b2a`):** Calling `destroy_all_children()` and recreating ~184 `St.Button`/`St.Icon` actors on every open, keystroke, and category switch caused 31.8 ms warm opens, 46.8 ms / 3-char search, and 60.4 ms / 3 category clicks. Caching reusable actors (invalidated only on `installed-changed`, `AppFavorites::changed`, or visual key changes) plus 60 ms search debounce reduced warm open to **1.73 ms** (18.4×), search to **0.63 ms** (74.3×), category switch to **5.70 ms** (10.6×), and 50-cycle open/close total from **1,706.96 ms → 25.11 ms** (68×).
5. **Outside-click & modal grab pattern (`134752d`, `c5d6c5c`, `a6a687f`):** Upstream `GrabHelper` (`grabHelper.js:156–168`) and `PopupMenuManager` (`popupMenu.js:1523–1527`) push the modal grab on the **popup/card actor itself** (not a full-screen transparent overlay), resolve the event actor with `global.stage.get_event_actor(event)` (not `event.get_source()`), and handle `BUTTON_PRESS` / `TOUCH_BEGIN` via `!actor.contains(targetActor)` (and `modalDialog.js:220` checks `this.contains(focus)` before popping modal). Using a separate transparent overlay with `event.get_source()` caused repeated outside-click vs. child-click regressions.
6. **Remaining architectural gap:** The floating launcher currently filters `Shell.AppSystem` directly in its own card rather than embedding upstream `SearchController` / `SearchResultsView`, so non-app search providers (files, settings, calculator) are not yet surfaced inside the floating card.
7. **MDK environment limitations observed:** `build/logs/test-desktop-panel.log` confirmed `Created surfaceless renderer without GPU`, `Xwayland glamor: GBM Wayland interfaces not available`, `VK_ERROR_INCOMPATIBLE_DRIVER` / `ZINK: failed to choose pdev`, and 25 s D-Bus timeouts for `org.freedesktop.secrets` and `org.gnome.keyring`. These are nested MDK limits, not launcher bugs.

## 2. Effective vs. Time-Wasting Debugging Methods

### Effective
- **Differential testing:** Changing `gsettings set` directly inside the running MDK `dbus-run-session` immediately separated GNOME Shell behavior from Control Center write failures.
- **Inspecting actual actor geometry / `St.ThemeNode`:** Checking `box.x`, `box.y`, `box.width`, `box.height`, and `panel.width`/`panel.height` caught `vfunc_get_preferred_width` overflow, `removeChrome` `-Infinity` allocation, and Yaru `!important` overrides immediately.
- **Reading upstream C/JS implementations before editing:** Reading `cc-ubuntu-panel.c:677–746` and `:853` exposed `g_settings_delay()` immediately.
- **`G_RESOURCE_OVERLAYS` fast loop:** Testing `patches/gnome-shell/*.patch` directly in MDK eliminated repeated multi-minute `.deb` rebuilds.

### Wasted Time
- **AT-SPI automation inside MDK:** `xdg-desktop-portal` blocked for ~25s on `org.freedesktop.secrets`, and AT-SPI scripts were brittle and slow.
- **Unprivileged `org.gnome.Shell.Screenshot.Screenshot` via D-Bus:** Blocked with `AccessDenied`.
- **Rebuilding `.deb` packages for small JS changes** before isolating the root cause.
- **Checking only `g_settings_bind` execution (via GDB/Broadway)** without checking whether the `GSettings` instance was in delayed-apply mode or confirming the value reached dconf.
- **Trusting `audit-runtime-rootfs.sh` without checking package-specific deliverables** (`geniusros-branding` missing while audit passed 37/37).

## 3. How Issues Could Have Been Detected Earlier
1. Run the differential `gsettings set` check **first** whenever a UI control doesn't affect runtime behavior.
2. Verify `g_settings_get_has_unapplied()` / never share a `GSettings` object that upstream passes to `g_settings_delay()`.
3. Test one feature at a time in MDK via `G_RESOURCE_OVERLAYS` before building packages.
4. Keep `audit-runtime-rootfs.sh` updated whenever a new GeniusROS package or asset is added.
