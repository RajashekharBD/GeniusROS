# GeniusROS Agent Guidelines (`AGENTS.md`)

Mandatory rules for coding agents working on GeniusROS. Derived from verified lessons in Phases 09, 09.1, and 10 (see `docs/development-lessons.md`, `docs/native-customization-guide.md`, `docs/debugging-playbook.md`, and `docs/feature-validation-checklist.md`).

## 1. Architecture & Source Integrity
- **Keep `source/` clean and unmodified.** Maintain all changes as tracked native patches under `patches/<package>/`.
- Regenerate patches using `git diff --no-color` from a clean temporary copy of `source/<package>/` and verify `patch -p1 --fuzz=0` exits `0`. Never hand-edit unified diff hunk counts.
- Prefer native upstream modifications over separate wrapper extensions or duplicate settings apps.
- Never modify the host operating system.

## 2. Single Component Architecture (Mandatory)
Applies to every remaining GeniusROS phase:
- Never create duplicate desktop components.
- Never run two docks, panels, launchers, notification systems, or Quick Settings implementations.
- Customize the existing upstream component directly.
- Extend existing functionality rather than replacing it with a parallel implementation.
- Integrate customization controls into the existing native GNOME Control Center.
- Introduce new components only when the required functionality does not exist upstream.
- Verify component uniqueness in MDK, Live ISO, and eventually the installed operating system.
- Preserve native functionality and system integration.

## 3. One Feature at a Time
For Phase 11 and all future phases, follow this exact loop:
1. Inspect upstream implementation.
2. Implement **one** feature.
3. Connect GSettings (dedicated immediate-mode instance).
4. Test directly in MDK (using `G_RESOURCE_OVERLAYS` for Shell JS before building `.deb`s).
5. Test through Control Center.
6. Verify actual visual functionality (not just compilation or CSS strings).
7. Obtain user confirmation.
8. Move to the next feature.
9. Build only affected final packages -> run audit -> verify in ISO -> create Git checkpoint.

## 3. Mandatory GSettings & Control Center Rules
- **Never bind GeniusROS controls to a `GSettings` instance passed to `g_settings_delay()`.** In `panels/ubuntu/cc-ubuntu-panel.c`, `self->gnome_shell_settings` is permanently delayed by `cc_ubuntu_panel_util_set_extension_enabled()`. Always use a dedicated immediate-mode `GSettings *` (such as `self->geniusros_panel_settings`).
- Every widget added to `cc-ubuntu-panel.blp` must have a matching struct field and `gtk_widget_class_bind_template_child` call.
- For subpages inside `CcPanel`, **never** set `child: Adw.ToolbarView` on `template $CcUbuntuPanel: $CcPanel` (it overwrites `CcPanel`'s internal `priv->navigation` `Adw.NavigationView`, causing `Page '...' is already in navigation stack`). Wrap the landing page and every subpage as `[subpage] Adw.NavigationPage` children directly inside `template $CcUbuntuPanel`, and guard `cc_panel_push_subpage()` with `cc_panel_get_visible_subpage (CC_PANEL (self)) != page`.
- Use `Gtk.ColorDialogButton` + `Adw.ActionRow` for colors, percentage sliders for opacity, pixels for geometry, and milliseconds for delays/durations.
- Selective reset buttons must call `g_settings_reset()` only on their own feature group's keys.

## 4. Mandatory GNOME Shell & MDK Rules
- Use `G_RESOURCE_OVERLAYS` via `scripts/test-desktop-panel.sh` on host `/usr/bin/gnome-shell --devkit --wayland --mode=ubuntu` for fast JS iteration. Do not preload staged `libgnome-shell.so` over host libraries (prevents duplicate `ShellGlobal` GType registration).
- For iterative Control Center C/Blueprint/GResource edits, use `./scripts/dev-build-gcc.sh` (persistent Meson/Ninja tree inside `build/build-chroot/tmp/geniusros-dev-gcc`) + `./scripts/test-desktop-panel.sh --dev-gcc` before rebuilding `.deb` packages.
- Always pass `--geniusros-rev <N>` to `./scripts/validate-package.sh <pkg> --geniusros-rev <N>` so only the target revision is scanned.
- Add `!important` to GeniusROS inline CSS on `#panel` where Yaru theme rules use `!important`.
- Preserve inline styles across `js/ui/overview.js` transitions.
- Use `untrackChrome()` / `trackChrome()` + `_queueUpdateRegions()` — never `removeChrome()` on `panelBox`.
- Check `org.gnome.desktop.interface` `enable-animations` (not only `St.Settings.get().enable_animations`) and pass `animationRequired: true` for animations that must run inside devkit.
- For Cairo-drawn `Slider`/`BarLevel` widgets (`QuickSlider`), style `-barlevel-active-background-color`, `-barlevel-background-color`, and `color`, then call `queue_repaint()`. For `QuickMenuToggle`, style inner `contents` and `_menuButton` with RTL-aware split `border-radius` and hook `notify::checked`/`notify::visible`.
- Place independent `org.gnome.shell` schema patch hunks at non-overlapping anchors (e.g., before `welcome-dialog-last-shown-version` vs after `geniusros-panel-*`) so patches apply with `--fuzz=0`.
- For modal popups/launchers, follow upstream `GrabHelper` (`grabHelper.js:156–168`) and `PopupMenuManager` (`popupMenu.js:1523–1527`): push modal on the popup/card actor itself, resolve clicks with `global.stage.get_event_actor(event)` and `!actor.contains(targetActor)` (never rely on a transparent overlay's `event.get_source()`), and guard `ease({onComplete})` callbacks with a monotonic transition token and explicit FSM (`CLOSED`/`OPENING`/`OPEN`/`CLOSING`).
- Never intercept `Overview.show()` *after* `this._shown = true;`, and always guard programmatic `dash.showAppsButton.checked` updates against re-entering Ubuntu Dock's `notify::checked` handler (`docking.js:2538–2558`).
- Do not spend time building brittle AT-SPI automation scripts or relying on unprivileged D-Bus screenshots (`AccessDenied`).
- **Development efficiency (mandatory):** inspect only source files relevant to the current issue; reuse existing reports, build artifacts and prior findings; never rescan the whole repository. Reuse persistent build environments/compiler caches, rebuild only affected components, and run independent checks in parallel where safe. Do not repeatedly extract source packages or rebuild the rootfs/ISO for individual corrections. Use bounded diagnostic timeouts; if an investigation exceeds 10 minutes without meaningful progress, checkpoint findings and reassess. Never trade correctness, security or stability for speed.
- **Upstream Dock criticals (Phase 22 backlog):** 202 `st_widget_get_theme_node ... not in the stage` criticals per MDK run reproduce identically with unmodified upstream Ubuntu Dock; they are not GeniusROS-specific. Do not re-investigate unless they cause a functional regression. `geniusros-dash-lifecycle.patch` already reduces the count from 214 to 202.
- **GRUB theme regression (Phase 17.1, VBox-verified):** v2 theme (empty `title-text: ""`, `loadfont` placed before `terminal_output gfxterm`, custom PF2 font references) was rejected entirely by GRUB 2.14 in VirtualBox — default text menu instead of the theme, despite all assets being present in the ISO. Structural checks (asset presence, property names in `gfxmenu.mod`) did **not** predict this. Rules: build from the last VBox-proven theme structure and change one mechanism at a time; `loadfont` goes **after** `terminal_output gfxterm` (canonical Ubuntu order); never use an empty `title-text` (use a single space to suppress the default title); validate every GRUB theme change by an actual boot (VBox), not by ISO contents alone. Countdown uses the supported `progress_bar` with `id = "__timeout__"`, not `@TIMEOUT_NOTIFICATION_*@` labels (those overlapped/corrupted in VBox).
- **MDK runtime stability (Phase 19.1, VBox/MDK-verified):** (1) Isolate `HOME` plus XDG user directories (`Desktop`, `Documents`, … + `user-dirs.dirs`) in the MDK harness — otherwise DING resolves the *host* `~/Desktop`, crashes when absent, and the shell relaunches it in a loop. (2) `g_variant_iter_loop` formats must match the actual D-Bus signature element types (`ao` → `"o"`, never `"&s"`; `a{sv}` → `"{&sv}"`) — a mismatch is a hard GLib critical, hit in Phase 19 battery enumeration. (3) Nested MDK sessions have no PAM/gdm to set the session env: export `XDG_SESSION_TYPE=wayland` and call `dbus-update-activation-environment` after Wayland-socket discovery, or D-Bus-activated apps (Nautilus, Settings) inherit an empty session type and no display.
- **Shell patch ordering (Phase 19 regression):** MDK startup died at the 6th patch because the harness copied only `js/`+`data/` while a patch also touched `po/POTFILES.in` — production (full tree) worked, MDK diverged. Rules: `patches/gnome-shell/order.txt` is the single explicit application order, read by **both** `scripts/test-desktop-panel.sh` and `scripts/build-package.sh` (glob fallback only when no order file exists); the MDK harness copies the **full** `source/gnome-shell/` tree before patching; every patch application is logged by filename to a fresh `build/logs/test-desktop-panel.log` (truncated at harness start, session output appends) and aborts loudly on the first `--fuzz=0` failure. Never add a patch hunk outside the harness-copied tree without checking both paths apply it identically.
- **MDK hardware detection stability (Phase 19.2):** Dedicated `GCancellable` for hardware operations must not be cancelled on every panel busy/idle toggle — the shared panel cancellable is cancelled by `cc_panel_deactivate()` on switch, aborting detection/installs mid-flight. Use a panel-instance‑level cancellable created once and cleared only on dispose; never cancel it from `geniusros_hw_set_busy()`. A cancelled detection subprocess loops `G_IO_ERROR_CANCELLED` → `geniusros_hw_set_busy(FALSE)` → re‑cancels → infinite restart. Validate that `ubuntu-drivers devices` completes and prints `"0 GPU(s), no PRIME controls"` without repeated "starting detection" spurious re‑triggers.
- **Hardware safety and simulation (Phase 19.3):** Charge-threshold writes must be capability-gated by UPower (`ChargeThresholdSettingsSupported`/`ChargeThresholdSupported`), validate `0 ≤ start < end ≤ 100`, and be sequenced end=100 → start → end; never write on virtual batteries. Per-application dedicated-GPU launch uses only standard `__NV_PRIME_RENDER_OFFLOAD=1` / `__GLX_VENDOR_LIBRARY_NAME=nvidia` environment variables with `prime-select` as authority. An optional `GENIUSROS_HW_FIXTURE` keyfile may replace UPower properties **before** UI logic; it is never active by default, must label the group "(simulated)", must ignore live `PropertiesChanged`, and must block all hardware writes. Validate multiple capacities/health conditions with a fixture, not by changing production backends.

## 5. Build, Packaging & Runtime Audit Rules
- Always run the differential test (`gsettings set` vs Control Center UI) first when diagnosing UI-to-runtime bugs.
- Scope `.deb` selection globs strictly to `<pkg>_*+geniusros*.deb` to prevent cross-package artifact contamination.
- Never use `! -name "*-dev_*"` across package directories — `geniusros-branding_0.1.1-dev_all.deb` matches that pattern and will be silently excluded. Exclude only `gnome-control-center-dev_*`.
- Update `manifests/resolved-packages.txt` with `dpkg-query --admindir=build/runtime-rootfs/var/lib/dpkg -W` (no `sudo chroot` required).
- Always run `./scripts/audit-runtime-rootfs.sh` and require `FAIL=0` (verifying `gnome-shell`, `gnome-control-center`, `gnome-shell-ubuntu-extensions`, `geniusros-branding`, and branding/theme assets) before building an ISO.
- Run `update-initramfs -u` after installing or updating Plymouth theme assets.
- Keep `build/iso/` and `build/iso/GeniusROS-runtime-test-amd64.iso` owned by the invoking development user (never leave root-owned ISOs in `build/iso/`, which causes `grub-mkrescue`/`xorriso` to fail with `Permission denied`). `scripts/build-dev-iso.sh` must preflight-check output directory/file ownership and permissions, write to a temporary ISO file, validate it with `scripts/validate-dev-iso.sh`, and only then atomically replace the target ISO (preserving the previous working ISO on any failure).
- Do not rebuild unrelated packages or regenerate ISOs for speculative fixes.

## 6. Mandatory UI/UX and Performance Standard (All Current & Future Phases)
- Modern, polished, consistent visual appearance with proper light and dark theme contrast and responsive layouts.
- Fast response to mouse and keyboard input; smooth, interruptible animations respecting accessibility and reduced-motion (`org.gnome.desktop.interface` `enable-animations`).
- Correct focus, event propagation, and reliable rapid repeated interactions.
- Minimal CPU, RAM, and GPU overhead: no unnecessary polling, no background daemons, no repeated actor reconstruction, no memory/signal/timer/modal-grab leaks.
- Zero duplicate native components; zero arbitrary delays or cooldowns to hide lifecycle bugs.
- Measure before/after performance, test rapid repeated interactions and animation interruption/cancellation, compare against native GNOME behavior, and distinguish MDK environment limits from real regressions.

## 7. Permanent Performance-Driven Engineering Standard (Mandatory, All Phases)
This extends — never replaces — the existing roadmap and §§1–6. Every significant feature must be evaluated for functionality, UI/UX, accessibility, performance, and resource use; verify with `docs/feature-validation-checklist.md` §7–8 and `performance/README.md`.

- **UI/UX:** professional, polished, consistent light/dark appearance; efficient information density; minimal navigation depth (hub + subpages, no duplicate components — §2).
- **Responsiveness:** fast startup, immediate input response, smooth interruptible animations at display refresh rate, consistent frame pacing, zero arbitrary delays/cooldowns.
- **Resources:** low CPU/RAM/GPU/storage overhead; no unnecessary background services or daemons; reuse native Ubuntu/GNOME mechanisms (systemd, cgroups v2, ZRAM, PSI, systemd-oomd) — never build competing resource managers or disable essential services blindly.
- **Source-level rules (profile first, then fix):** lazy loading, async/deferred initialization, efficient caching/invalidation, no main-thread blocking on the startup/panel path. **Never add `*_sync` D-Bus/proxy/file calls to `*_static_init_func`, panel `*_init`, or application startup without measured justification** — e.g. upstream `cc_wwan_panel_static_init_func` (`mm_manager_new_sync`, 25 s service-start timeout in MDK) blocked Settings for ~25 s before the window existed; GeniusROS makes it async (`patches/gnome-control-center/geniusros-async-wwan-init.patch`). Defer nonessential work past first frame; hook `notify::`/changed signals instead of polling; clean up signals, sources, providers, and grabs. Async completions must also update already-visible instances (e.g. WWAN discovery attaches its `MMManager` to an open panel instead of requiring reopen; single-flight + a real `GCancellable`, cancelled-vs-error distinguished, storage add-once respected). Display CSS providers must be process-lifetime singletons or explicitly removed on finalize — never one-add-per-panel-construction (upstream `cc_mouse_test_new()` and our multitasking preview both leaked providers that way).
- **Measurement methodology:** monotonic high-resolution timing (`CLOCK_MONOTONIC`); repeated runs (median + percentiles, never one sample); record hardware/VM, software versions, renderer, and conditions; label every result **MDK / VirtualBox / physical hardware** — never present an MDK number as hardware truth. Measure cold + warm startup, first responsive window, panel switching, idle/active CPU, RSS/PSS, GPU, I/O, frame timing, repeated-operation stability, and leak growth (RSS/actors/signals across cycles). Readiness must mean the app's main loop dispatches work (e.g. a remote GApplication activation it answers), **not** merely stable RSS/thread counts and **not** D-Bus `Peer.Ping` (answered by the connection thread even while the main thread is blocked) — RSS plateaus while blocked on a sync call produce false-fast results (see `scripts/test-desktop-panel.sh` `wait_cc_ready`/`cc_responsive`).
- **Tooling:** use what exists — Sysprof/Perf, Strace, Heaptrack/Valgrind, Hyperfine, bpftrace/eBPF, `systemd-analyze`, MangoHud, PowerTOP — from `performance/`; do **not** install or ship profilers in the production ISO; keep large traces out of Git (`.gitignore`).
- **Targets (initial engineering goals, not verified results):** boot-to-login 5–10 s (SSD); idle RAM 1–1.5 GB; idle CPU 0–2%; Files warm <300 ms; Settings warm <500 ms, cold <1.5 s; panel switching <100 ms where practical; smooth rendering at refresh rate.
- **Compiler/boot:** Ubuntu flags + hardening are the baseline. Investigate O2/LTO/PGO per-component with before/after benchmarks (BOLT only with a proven workload); **never** globally enable `-O3`/`-Ofast`/`-march=native`. Preserve reproducible builds, ABI and hardware compatibility, and security hardening. Boot/initramfs/session-resource work happens only in its roadmap phase via native mechanisms.
- **Regression discipline:** store reproducible benchmark definitions + dated reports under `performance/benchmarks/` and `performance/reports/`; re-run baselines after significant changes; a measured regression blocks the checkpoint until explained or fixed. No empty placeholder directories or permanent profiling daemons.

## 8. Reference-Driven Development Standard (Mandatory, All Phases)
Applies automatically across all development, debugging, and optimization work without requiring repeated user instructions:

- **Core architecture:** preserve Ubuntu, GNOME Shell, Mutter, GTK4, Libadwaita, and native Linux architecture; reuse upstream components wherever practical; introduce new components or languages only when technically justified.
- **Mandatory comparative research:** evaluate relevant implementations from **Ubuntu, Zorin OS, Linux Mint, Pop!_OS, CachyOS, Bazzite, Wild OS, Fedora, Windows, and macOS**, reusing existing reference reports, extracted sources, and official upstream documentation without repeatedly downloading or re-analyzing the same OSes.
- **Research scope:** application installation/removal/updates/dependencies; CPU scheduling/prioritization/workloads; background task scheduling/idle-aware maintenance; RAM/swap/ZRAM/memory-pressure; GPU switching/gaming/hardware acceleration; battery/thermal/power; storage optimization/disk health; system snapshots/backups/recovery; boot performance/service initialization; UI/UX consistency/accessibility/responsiveness; security/sandboxing/permissions; crash handling/diagnostics/reliability.
- **Implementation rules:** (1) identify existing GeniusROS implementation; (2) compare reference implementations; (3) evaluate compatibility, performance, security, and maintenance cost; (4) prefer native upstream mechanisms; (5) adapt only technically justified improvements; (6) avoid redundant services, competing daemons, and unnecessary dependencies; (7) preserve all previously working functionality; (8) benchmark before and after performance changes; (9) validate actual functionality rather than package presence alone; (10) document decisions and remaining limitations. Never blindly copy configs, proprietary assets, or architecture-specific optimizations, and never weaken security for performance.
- **Development efficiency:** use targeted research, incremental builds, existing caches, and consolidated ISO builds; do not expand phase scope unnecessarily; record discoveries for future phases.

## 9. Complete Subsystem Integration & Validation Standard (Mandatory, All Phases)
Shift from reactive error correction to complete subsystem integration and validation before any ISO build:

- **Reference-driven implementation:** Before modifying any subsystem, examine the complete upstream implementation; reuse existing research from **Wild OS, Zorin OS, Pop!_OS, Linux Mint, CachyOS, and Bazzite**; understand dependencies, configuration, services, execution sequence, security, error handling, and recovery; document which reference findings are applied and why; never blindly copy incompatible configs.
- **Complete subsystem validation:** Before declaring any feature complete, verify required packages/libraries, runtime executable dependencies, configuration schema compatibility, service/process lifecycle, permissions/security policies, cross-component integration, error handling/recovery, live-session vs installed-system behaviour, UI/UX consistency, and regression compatibility.
- **Build discipline:** Do not use ISO builds as the primary debugging mechanism; run targeted tests before building; reuse existing build infrastructure and cached research; consolidate related corrections; make missing mandatory dependencies fatal; never declare a subsystem functional based solely on YAML validation, compilation, or `.deb` creation; distinguish implementation completion from runtime validation; never claim successful installation until the installed system boots independently.

## 10. Autonomous Development, QA & Completion Standard (Mandatory)
- **Persistent status:** Maintain `docs/DEVELOPMENT_STATUS.md` with current phase, verified functionality, failed/blocked/untested items, latest commit, and next planned action.
- **Validation classification:** Report every check strictly as `PASS`, `FAIL`, `BLOCKED` (missing permission/hardware), or `NOT TESTED` — never report untested functionality as `PASS`.
- **Minimize user involvement:** Complete all non-privileged implementation, validation, and commits autonomously; when interactive `sudo` or physical/VM access is genuinely required, explain the exact blocker and provide one consolidated command.
- **Definition of completion:** GeniusROS is complete only when ISO boot, unattended Calamares install, independent installed-system boot, desktop UI/UX, networking, App Center, AppArmor/security, hardware support, updates/recovery, measured performance, and regression tests all pass.
