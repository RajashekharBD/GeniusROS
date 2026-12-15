# GeniusROS Feature Validation Checklist

Use this checklist for **one feature at a time** in Phase 11+. Do not mark a feature complete based solely on compilation, schema checks, or visible widgets.

## 1. Upstream Inspection
- [ ] Read the upstream source implementation and GSettings schema before designing changes.
- [ ] Confirm whether existing native keys can be reused without duplicating settings.
- [ ] Confirm no upstream helper calls `g_settings_delay()` on the `GSettings` instance to be bound.
- [ ] Confirm whether upstream code overwrites inline CSS (`style = ...`), transforms, or chrome tracking on transitions.

## 2. Implementation & Patch Hygiene
- [ ] Keep `source/` clean and unmodified.
- [ ] Implement exactly one feature per iteration.
- [ ] Regenerate patch using `git diff --no-color` from a clean temporary copy of `source/<pkg>`.
- [ ] Verify `patch -p1 --fuzz=0` exits `0` against fresh `source/<pkg>`.
- [ ] Pass `bash -n` on any modified script and check JS files with `gjs -m` for zero `SyntaxError`.

## 3. Direct MDK Verification (Before Building `.deb`s)
- [ ] Test native GNOME Shell JS changes via `G_RESOURCE_OVERLAYS` (`./scripts/test-desktop-panel.sh`).
- [ ] Verify `gsettings get` / `gsettings set` directly inside the MDK `dbus-run-session`.
- [ ] Confirm the Shell receives the `changed::` signal and produces the expected actor geometry / computed style.
- [ ] Verify overview transitions, session mode updates, and Dock coexistence do not revert the feature.
- [ ] Verify animations respect `org.gnome.desktop.interface` `enable-animations` (and pass `animationRequired: true` if affected by devkit).

## 4. Control Center Verification
- [ ] Confirm widget is bound with `gtk_widget_class_bind_template_child` and an immediate-mode `GSettings` instance.
- [ ] Confirm every `Adw.ActionRow` / `Adw.SwitchRow` / `Adw.SpinRow` / `Adw.ComboRow` `title`, `subtitle`, and `StringList` label renders visibly with **no unescaped `&` characters** (Pango markup silently blanks labels containing raw `&`; use `and` or `&amp;`).
- [ ] Confirm modifying the widget updates `gsettings get` immediately in the shared dconf DB.
- [ ] Confirm color pickers, percentage/ms mappings, and selective reset buttons work without affecting unrelated settings.
- [ ] Confirm zero new JS, GTK, or GLib critical errors in the session log.

## 5. User Confirmation & Packaging
- [ ] Obtain user confirmation of actual visual functionality before moving to the next feature.
- [ ] Increment only affected package revision(s) (`--geniusros-rev <N>`).
- [ ] Clear stale `.deb`s for rebuilt packages or verify `prepare-runtime-rootfs.sh` selects the exact intended `<pkg>_*+geniusros<N>*.deb`.
- [ ] Never break `geniusros-branding_0.1.1-dev_all.deb` installation or `gnome-shell-ubuntu-extensions`.
- [ ] Run `./scripts/validate-package.sh <pkg>` for each rebuilt package.
- [ ] Update `manifests/resolved-packages.txt` via `dpkg-query --admindir=build/runtime-rootfs/var/lib/dpkg -W`.
- [ ] Run `./scripts/audit-runtime-rootfs.sh` and require `FAIL=0`.

## 6. ISO & Checkpoint
- [ ] Build ISO via `./scripts/build-dev-iso.sh` and verify kernel, initramfs (including Plymouth), branding, Dock, Top Panel, and the new feature in VirtualBox.
- [ ] Preserve the previous working ISO until the new ISO passes.
- [ ] Update `DEVELOPMENT_ROADMAP.md` and create a phase checkpoint doc + Git tag on `develop`.

## 7. Mandatory UI/UX & Performance Gate (Phase 15+)
- [ ] Modern, consistent typography, spacing, alignment, and light/dark theme contrast.
- [ ] Fast mouse/keyboard input response; smooth, interruptible compositor animations respecting `org.gnome.desktop.interface` `enable-animations`.
- [ ] Measured before/after latency and comparison against unmodified GNOME under the same MDK environment.
- [ ] Rapid repeated interactions and animation interruption/cancellation tested with zero actor, signal, timer, or modal grab leaks.
- [ ] No unnecessary polling, background daemons, duplicate native components, or arbitrary delays/cooldowns.
- [ ] Nested MDK limitations (surfaceless renderer, Vulkan/ZINK fallback, keyring timeouts) documented separately from real regressions.
