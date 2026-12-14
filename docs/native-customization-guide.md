# GeniusROS Native Customization Guide

Proven implementation patterns distilled from Phases 09, 09.1, and 10. All customizations modify upstream packages via tracked patches under `patches/` — keep `source/` clean and unmodified.

## 1. Native GNOME Shell Modifications (`patches/gnome-shell/*.patch`)
- Modify upstream JS modules directly (`js/ui/panel.js`, `js/ui/layout.js`, `js/ui/overview.js`) and schema (`data/org.gnome.shell.gschema.xml.in`).
- Do **not** create separate wrapper extensions for native shell components.
- Guard optional schema keys with `global.settings?.settings_schema?.has_key('geniusros-...')` before reading or connecting signals (`panel.js`, `layout.js`).
- Regenerate patches from a clean temporary copy of `source/` using `git diff --no-color`, and verify with `patch -p1 --fuzz=0`. Never hand-edit unified diff hunk headers.

## 2. Native GNOME Control Center Integration (`patches/gnome-control-center/*.patch`)
- Add controls directly to `panels/ubuntu/cc-ubuntu-panel.blp` using native GTK4/Libadwaita widgets (`Adw.PreferencesGroup`, `Adw.SwitchRow`, `Adw.SpinRow`, `Adw.ComboRow`, `Adw.ActionRow` + `Gtk.ColorDialogButton`, `Adw.ButtonRow`).
- For every new widget in `cc-ubuntu-panel.blp`:
  1. Add the struct pointer in `struct _CcUbuntuPanel` (`cc-ubuntu-panel.c`).
  2. Call `gtk_widget_class_bind_template_child` in `cc_ubuntu_panel_class_init()`.
  3. Clean up any owned `GSettings *` via `g_clear_object()` in `cc_ubuntu_panel_dispose()`.
- Note: `patches/gnome-control-center/geniusros-desktop-panel.patch` renames `gnome-ubuntu-panel.desktop.in` to `GeniusROS Desktop`.

## 3. GSettings Schema Creation
- Define new keys in the component's native schema (`data/org.gnome.shell.gschema.xml.in` for `org.gnome.shell`).
- For existing Ubuntu Dock keys (`org.gnome.shell.extensions.dash-to-dock`), reuse native keys (`custom-background-color`, `background-color`, `background-opacity`, `intellihide`, `intellihide-mode`, `autohide`, `autohide-in-fullscreen`, `show-delay`, `hide-delay`, `animation-time`, `require-pressure-to-show`, `pressure-threshold`) instead of duplicating them.
- Note: raw `org.gnome.shell.gschema.xml.in` contains meson placeholders (e.g., line 67 `favorite-apps`), so validate the compiled schema via the actual package build or compiled `build/runtime-rootfs/usr/share/glib-2.0/schemas/`.

## 4. Immediate-Mode GSettings Bindings
- **Mandatory rule:** Never bind GeniusROS UI controls to a `GSettings` instance that upstream passes to `g_settings_delay()`.
- In `cc-ubuntu-panel.c`, `self->gnome_shell_settings` is passed to `g_settings_delay()` inside `cc_ubuntu_panel_util_set_extension_enabled()`, which permanently switches it to delayed-apply mode.
- Always allocate a dedicated immediate-mode instance (e.g., `self->geniusros_panel_settings = g_settings_new_full(schema, NULL, NULL);`) and verify upstream never calls `g_settings_delay()` on it.

## 5. Color Picker & Numeric Value Mappings
- Use `Gtk.ColorDialogButton` with `Gtk.ColorDialog` (`with-alpha: true` for border colors, `with-alpha: false` for solid background colors paired with an opacity slider).
- Synchronize bidirectionally using `geniusros_sync_color_button()` (comparing with `gdk_rgba_equal()` before setting to avoid signal loops) and `gdk_rgba_to_string()` on `notify::rgba` (comparing with `g_strcmp0()` before calling `g_settings_set_string()`).
- Convert scale/percentage/unit controls with `g_settings_bind_with_mapping`:
  - `0.0–1.0` <-> `0–100%`: `geniusros_percent_get_mapping` / `geniusros_percent_set_mapping`.
  - seconds <-> milliseconds: `geniusros_ms_get_mapping` / `geniusros_ms_set_mapping`.
  - enum/string <-> `Adw.ComboRow` index: `geniusros_panel_pos_{get,set}_mapping`, `geniusros_intellihide_mode_{get,set}_mapping`.

## 6. Settings Change Signal Handling
- In GNOME Shell JS, connect `changed::<key>` signals using `this._geniusSettings.connectObject(...)` so signals are cleanly managed with actor lifecycle.
- Group keys by effect (e.g., `styleKeys` -> `_applyGeniusPanelStyle()`, `behaviorKeys` -> `updateGeniusPanelChrome()` + `_syncGeniusPanelAutohide()`).

## 7. Dynamic CSS, Yaru Overrides & Actor Styling
- Ubuntu's Yaru theme uses `!important` rules on `#panel` (e.g., `background-color: #131313 !important; box-shadow: none !important;`). Append `!important` to GeniusROS inline CSS properties applied via `this.set_style(...)` so theme rules do not override user settings.
- Parse custom colors with `Cogl.Color.from_string(bgColorStr)` and format `rgba(r, g, b, opacity)` with opacity clamped to `[0, 1]`.

## 8. Actor Allocation, Geometry & Overview Transitions
- When applying horizontal margins to `Panel`, subtract `marginH * 2` in `vfunc_get_preferred_width()` so the panel never overflows the monitor width.
- Never call `removeChrome(this.panelBox)` to toggle struts/fullscreen tracking — it unparents the actor and breaks allocation. Use `untrackChrome(this.panelBox)` + `trackChrome(this.panelBox, { affectsStruts, trackFullscreen })` + `_queueUpdateRegions()`.
- Always check every upstream call site that writes `Main.panel.style` (all 4 sites in `js/ui/overview.js`) and route them through helper methods that preserve the active GeniusROS inline style string.

## 9. Animations & Accessibility Settings
- In MDK/devkit remote-access sessions, `St.Settings.get().enable_animations` can report `false` even when animations are enabled.
- Read the user's accessibility preference from `new Gio.Settings({ schema_id: 'org.gnome.desktop.interface' }).get_boolean('enable-animations')`, and pass `animationRequired: true` to Clutter `.ease(...)` calls (pattern verified in commit `ff9e9be` for Dock hover and reused in `panel.js`).
- Animate inner icon actors (`this.icon?._iconBin`) while observing hover on the outer reactive `DockAbstractAppIcon` to keep hitboxes stable.

## 10. Selective Reset Defaults
- Provide per-group reset buttons (`Reset GeniusROS Dock Defaults`, `Reset Dock Behavior Defaults`, `Reset Panel Defaults`).
- Call `g_settings_reset()` only on the explicit list of keys belonging to that group — never reset unrelated upstream preferences.

## 11. GResource Overlays in MDK (`scripts/test-desktop-panel.sh`)
- Keep host `/usr/bin/gnome-shell --devkit --wayland --mode=ubuntu` so all C libraries and GI namespaces remain coherent (avoids duplicate `ShellGlobal` GType errors).
- Apply `patches/gnome-shell/*.patch` with `patch -p1 --fuzz=0` onto a temporary copy of `source/gnome-shell/{js,data}` and export `G_RESOURCE_OVERLAYS` for `panel.js`, `layout.js`, and `overview.js` (falling back to `gresource extract` from `build/runtime-rootfs/usr/lib/gnome-shell/libshell-18.so`).
- Stage `ubuntu-dock@ubuntu.com` via `XDG_DATA_DIRS`, compile isolated schemas + `99_geniusros-branding.gschema.override`, share one writable `DCONF_PROFILE` inside `dbus-run-session`, override `org.gnome.Settings` D-Bus activation to point at `build/runtime-rootfs/usr/bin/gnome-control-center`, and wait for the new nested `WAYLAND_DISPLAY` socket before launching Control Center.

## 12. Registering Additional Control Center Subpages (Phase 12.1+)
`GeniusROS Desktop` uses GNOME Control Center's native `cc_panel_push_subpage(CC_PANEL (self), page)` API with `[subpage] Adw.NavigationPage` children inside `template $CcUbuntuPanel: $CcPanel` (matching upstream `panels/display/cc-display-panel.blp`).
- **Critical pitfall (fixed in `+geniusros13`):** Never set `child: Adw.ToolbarView` directly on `template $CcUbuntuPanel: $CcPanel` — it overwrites `CcPanel`'s internal `priv->navigation` `Adw.NavigationView`, causing `Adwaita:CRITICAL: Page 'Dock' is already in navigation stack`. Always wrap the landing page as the **first `[subpage]`** inside `template $CcUbuntuPanel` and guard `cc_panel_push_subpage()` with `cc_panel_get_visible_subpage (CC_PANEL (self)) != page`.

To add a future category (e.g., Launcher & Overview, Shortcuts & Gestures, Window Management):
1. Add an activatable `Adw.ActionRow` (`geniusros_nav_<name>_row`) with a symbolic prefix icon and `go-next-symbolic` suffix inside `geniusros_categories_group`.
2. Add a `[subpage] Adw.NavigationPage geniusros_<name>_page` **inside** `template $CcUbuntuPanel: $CcPanel` wrapping `Adw.ToolbarView` -> `[top] Adw.HeaderBar {}` + `Adw.PreferencesPage`.
3. Add both widget pointers to `struct _CcUbuntuPanel`, bind them with `gtk_widget_class_bind_template_child`, and append `{ self->geniusros_nav_<name>_row, self->geniusros_<name>_page }` to `geniusros_nav_items[]` in `cc_ubuntu_panel_init()`.
4. Keep each new category's GSettings instance dedicated and immediate-mode (never `self->gnome_shell_settings`).

## 13. Fast Incremental Development Workflow
- **GNOME Shell JS edits:** edit/regenerate `patches/gnome-shell/*.patch` and run `./scripts/test-desktop-panel.sh` directly (`G_RESOURCE_OVERLAYS` — no `.deb` rebuild).
- **GNOME Control Center C/Blueprint/GResource edits:** run `./scripts/dev-build-gcc.sh` (persistent Meson/Ninja cache inside `build/build-chroot/tmp/geniusros-dev-gcc`, outputs `build/dev-gcc/bin/gnome-control-center` without modifying `build/runtime-rootfs`, `build/packages/`, or `build/iso/`), then launch `./scripts/test-desktop-panel.sh --dev-gcc`.
- **Final production package build (only after MDK confirmation):** `./scripts/build-package.sh gnome-control-center --geniusros-rev <N>` and `./scripts/validate-package.sh gnome-control-center --geniusros-rev <N>`.
