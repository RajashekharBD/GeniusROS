# Phase 11 Checkpoint — Native Quick Settings Customization

- **Status:** Completed and verified in MDK and VirtualBox ISO interactive testing
- **Git Tag:** `phase-11-checkpoint`
- **Previous Checkpoint:** `phase-10-checkpoint` (`3123aac`)

## Final Verified Package Versions (`manifests/resolved-packages.txt`)

| Package | Version |
|---|---|
| `gnome-shell` | `50.1-0ubuntu1.5+geniusros5` |
| `gnome-shell-common` | `50.1-0ubuntu1.5+geniusros5` |
| `gnome-shell-extension-prefs` | `50.1-0ubuntu1.5+geniusros5` |
| `gnome-control-center` | `1:50.3-0ubuntu0.3+geniusros10` |
| `gnome-control-center-data` | `1:50.3-0ubuntu0.3+geniusros10` |
| `gnome-control-center-faces` | `1:50.3-0ubuntu0.3+geniusros10` |
| `gnome-shell-ubuntu-extensions` | `50.26.04.8ubuntu+geniusros7` |
| `geniusros-branding` | `0.1.1-dev` |

- Runtime rootfs audit (`scripts/audit-runtime-rootfs.sh`): **`PASS=45 WARNING=0 FAIL=0`**
- Preserved ISO on disk: `build/iso/GeniusROS-runtime-test-amd64.iso` (`1.7G`, `Dec 14 14:54`)

## Tracked Native Patches & Scripts

- `patches/gnome-shell/geniusros-quick-settings.patch` (`data/org.gnome.shell.gschema.xml.in`, `js/ui/boxpointer.js`, `js/ui/quickSettings.js`)
- `patches/gnome-control-center/geniusros-desktop-panel.patch` (`panels/ubuntu/cc-ubuntu-panel.blp`, `panels/ubuntu/cc-ubuntu-panel.c`)
- `scripts/test-desktop-panel.sh` (`G_RESOURCE_OVERLAYS` extended for `quickSettings.js` and `boxpointer.js`, plus isolated schema merge for testing pre-build keys)

Upstream `source/` remains clean and unmodified.

## All 21 Quick Settings Keys (`org.gnome.shell`)

| # | Group | Key | Type | Default |
|---|---|---|---|---|
| 1 | Appearance | `geniusros-quick-settings-corner-radius` | `i` | `24` |
| 2 | Appearance | `geniusros-quick-settings-custom-background` | `b` | `false` |
| 3 | Appearance | `geniusros-quick-settings-background-color` | `s` | `'rgb(36, 36, 36)'` |
| 4 | Appearance | `geniusros-quick-settings-background-opacity` | `d` | `0.94` |
| 5 | Appearance | `geniusros-quick-settings-border-width` | `i` | `0` |
| 6 | Appearance | `geniusros-quick-settings-border-color` | `s` | `'rgba(255, 255, 255, 0.14)'` |
| 7 | Appearance | `geniusros-quick-settings-shadow` | `b` | `true` |
| 8 | Appearance | `geniusros-quick-settings-padding` | `i` | `18` |
| 9 | Appearance | `geniusros-quick-settings-tile-spacing` | `i` | `12` |
| 10 | Tiles | `geniusros-quick-settings-tile-corner-radius` | `i` | `24` |
| 11 | Tiles | `geniusros-quick-settings-tile-custom-colors` | `b` | `false` |
| 12 | Tiles | `geniusros-quick-settings-tile-active-color` | `s` | `'rgb(53, 132, 228)'` |
| 13 | Tiles | `geniusros-quick-settings-tile-inactive-color` | `s` | `'rgba(255, 255, 255, 0.10)'` |
| 14 | Tiles | `geniusros-quick-settings-tile-active-text-color` | `s` | `'rgb(255, 255, 255)'` |
| 15 | Tiles | `geniusros-quick-settings-tile-inactive-text-color` | `s` | `'rgb(255, 255, 255)'` |
| 16 | Sliders | `geniusros-quick-settings-slider-custom-colors` | `b` | `false` |
| 17 | Sliders | `geniusros-quick-settings-slider-active-color` | `s` | `'rgb(53, 132, 228)'` |
| 18 | Sliders | `geniusros-quick-settings-slider-inactive-color` | `s` | `'rgba(255, 255, 255, 0.20)'` |
| 19 | Sliders | `geniusros-quick-settings-slider-handle-color` | `s` | `'rgb(255, 255, 255)'` |
| 20 | Animations | `geniusros-quick-settings-animations` | `b` | `true` |
| 21 | Animations | `geniusros-quick-settings-animation-duration` | `i` | `150` |

## Reusable Implementation Patterns & Lessons

- **Dedicated immediate-mode `GSettings` worked on the first build:** Applying Phase 10's `g_settings_delay` lesson immediately (`self->geniusros_qs_settings` in `cc-ubuntu-panel.c`) prevented any delayed-apply UI-to-Shell desync across all 21 controls.
- **Patch ordering & conflict avoidance:** Placing new `org.gnome.shell` keys before `welcome-dialog-last-shown-version` keeps `geniusros-quick-settings.patch` cleanly separated from `geniusros-floating-panel.patch` (`patch -p1 --fuzz=0` exits `0` for both).
- **Split-button tile geometry (`QuickMenuToggle`):** Styling both the inner `QuickToggle` (`contents`) and `_menuButton` with RTL-aware split `border-radius`, and hooking `notify::checked` / `notify::visible`, keeps Wi-Fi, Bluetooth, Dark Style, and submenu toggles visually seamless.
- **Cairo-drawn sliders (`QuickSlider` / `Slider` / `BarLevel`):** Slider tracks and handles read `-barlevel-active-background-color`, `-barlevel-background-color`, and `color` from `St.ThemeNode` during `vfunc_repaint()`, so inline CSS must be paired with `item.slider.queue_repaint()`.
- **BoxPointer animation hook:** Storing optional `_geniusAnimDuration` / `_geniusAnimRequired` on `this._boxPointer` lets `QuickSettingsMenu` control open/close duration and respect `org.gnome.desktop.interface` `enable-animations` without duplicating `BoxPointer` positioning or `_muteInput`/`_muteKeys` logic.
- **Grid spacing:** Setting both CSS (`spacing-rows`, `spacing-columns`) and `this._grid.layout_manager.{rowSpacing,columnSpacing}` + `layout_changed()` applies tile spacing immediately.
- **Reapply on `open()` & `_completeAddItem()`:** Ensures styling survives popup close/reopen and applies to dynamically added tiles/sliders.
- **Selective reset:** `geniusros_reset_qs_cb()` resets only the 21 `geniusros-quick-settings-*` keys without touching Dock or Top Panel preferences.

Phase 12 has not started.
