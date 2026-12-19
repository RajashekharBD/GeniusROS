# Phase 19 — Consolidated Validation Report

Date: 2026-12-18
Close-out commits: `e97ba83` (implementation), `7e47524` (first report), final close-out commit (Brave provisioning + report).
Branch: `develop`

## 1. Scope

Phase 19 (Hardware and System Management) with consolidated recommendations R1–R6, R10, R17 integrated. Roadmap and recommendation register corrected: Phase 19 = hardware/system; Phase 20 = performance/gaming; Phase 21 = installer; Phase 22 = customization; Phase 23 = ISO/recovery/release; physical validation in Phase 25. No new phases created.

## 2. Implemented and MDK-validated

| Item | Status | Evidence |
|---|---|---|
| R1 Capability-gated detection | Completed (earlier + verified) | Virtual battery model/serial detection; switcheroo `0 GPU(s)` hides PRIME controls; thermal/hwmon rows only when sensors exist |
| Accurate battery information | Completed (earlier + verified) | Health = `EnergyFull/EnergyFullDesign×100`, wear, no 100% default; MDK virtual battery shows `Unavailable — virtual battery` |
| R2 Safe charge thresholds | Implemented + validated (read path; write path code-complete) | UPower `ChargeThresholdSettingsSupported` gate, Polkit via UPower D-Bus, `end=100 → start → end` ordering, `0 ≤ start < end ≤ 100`, virtual batteries blocked, MDK row hidden on virtual device |
| R3 Driver Manager state classification | Implemented | `Driver status` row: recommended / alternative / built-in / recommended-available / alternative-available / no-driver; empty-result message no longer claims all drivers work |
| R4 Isolated hardware simulation | Implemented + validated | `GENIUSROS_HW_FIXTURE` keyfile replaces UPower props before UI logic, labelled `Battery (simulated)`, ignores live `PropertiesChanged`, blocks writes; fixture with 50.002/38.149 produced **76.3% health / 23.7% wear** |
| R5 Per-app dedicated GPU launch | Implemented | Command entry + Launch button; `__NV_PRIME_RENDER_OFFLOAD=1`, `__GLX_VENDOR_LIBRARY_NAME=nvidia`; shown only when hybrid mode + discrete GPU present |
| R6 Fingerprint integration | Verified (Phase 18 implementation) | `fprintd-*` tools, `libpam-fprintd`, `gdm-fingerprint` PAM in runtime rootfs |
| R17 Fan/thermal | Verified read-only capability gating | MDK has no temp/fan hwmon rows; no PWM/EC writes; thermald enablement requires physical hardware |
| R10 App Center repo classification | Implemented in build script | `official-repos`/`free-repos` now include `geniusros-*`; applied on next runtime preparation |
| Wi-Fi / Bluetooth / network | Verified native (no code change) | NetworkManager active; no Wi-Fi HW or BlueZ adapter in WSL → controls correctly hidden; native device signals preserved |
| Complete Quick Settings | Verified native (no code change) | Native network/BT/volume/power-profile/DND items preserved; GPU toggle self-hides when schema key absent |
| Brave as only default browser | Implemented + ISO-validated | Official stable DEB repo with repository-specific keyring and `Signed-By`; `brave-browser 1.101.66` + `brave-keyring 1.20` installed in runtime rootfs and in ISO; alternatives and `text/html`, `http`, `https`, `chrome` MIME defaults point to Brave; desktop entry present; no Firefox/Chromium/Chrome packages; no sandbox flags changed |

## 3. Validation results

- All 9 patches apply with `--fuzz=0`; incremental Control Center build clean (no warnings).
- MDK production mode: `battery model='Microsoft Hyper-V Virtual Battery' virtual=1 ... health='Unavailable — virtual battery'`, `0 GPU(s), no PRIME controls`, `nvidia-smi details added`, **0** Control Center CRITICALs, **0** GVariant criticals, DING launched once, no DING Desktop error loop.
- MDK fixture mode: `simulated battery fixture loaded`, `virtual=0 design=50.00 full=38.15 health='76.3% health · 23.7% wear'`, **0** Control Center CRITICALs, no real hardware writes performed.
- Stability fixes preserved: dedicated hardware `GCancellable`, deterministic patch order, isolated HOME/XDG dirs, Nautilus session env, GVariant object-path formats.
- Controlled ISO build (`scripts/build-dev-iso.sh --zstd`): runtime audit `PASS=45 WARNING=0 FAIL=0`, zstd squashfs, BIOS+UEFI El Torito verified, ISO SHA-256 `335c6cc22eb9388e1b8aab733737bf33b7b7655ddffd07051c7ec42fed6ef93c`, owned by development user. Previous working ISO preserved as `GeniusROS-runtime-test-amd64-phase19-prev.iso`.
- ISO contents verified read-only: Brave package status, signed-by repo file, keyring, desktop entry, MIME defaults, and absence of redundant browsers inside `casper/filesystem.squashfs`.

## 4. Not validated / pending (not claimed complete)

- **Charge threshold writes / GPU mode switching / per-app offload execution**: code-complete but cannot be exercised in MDK (virtual battery lacks threshold support; switcheroo reports 0 GPUs). Require Phase 25 physical hardware validation.
- **Interactive VirtualBox boot and physical-hardware validation** remain pending (Phase 25). MDK and read-only ISO inspection are not hardware truth.
- **Fan controls**: intentionally not exposed (no safe generic interface) — capability-gated read-only telemetry only.
- **thermald**: not installed in current rootfs; enablement to be verified on real hardware (Phase 25).
- **MDK vs physical**: all results above are MDK; none are presented as hardware truth.

## 5. Changes persisted

- Source changes: only tracked native patches (`patches/gnome-control-center/geniusros-hardware-drivers.patch`) and build scripts; `source/` clean.
- Roadmap and register updated; AGENTS.md gained permanent hardware-safety and fixture rules.
- One controlled zstd ISO build performed with the previous working ISO preserved; no unrelated packages rebuilt.
- `manifests/resolved-packages.txt` regenerated from the runtime rootfs dpkg database (1063 lines).
- Commits: `e97ba83`, `7e47524`, plus the final close-out commit.

## 6. Phase 20 not started

Performance/gaming work (R7/R8/R9) remains deferred to Phase 20 with mandatory controlled benchmarks. **Phase 19 is closed**: the Brave blocker is resolved and validated in the production ISO. Remaining hardware-dependent behaviour is explicitly assigned to Phase 25; no Phase 20 work started.

## 7. Runtime regression investigation (post-close-out)

### 7.1 Dock `st_widget_get_theme_node` criticals
- Stack traces (temporary diagnostic instrumentation) pointed to core `dash.js` `DashItemContainer.vfunc_get_preferred_height/width` measuring dock item containers during overview transitions before they re-enter the stage.
- Added tracked patch `patches/gnome-shell/geniusros-dash-lifecycle.patch` with a `get_stage()` guard, plus stage guards in Ubuntu Dock `DashSlideContainer.vfunc_allocate` and deferred style application in `theming.js` (`geniusros-dock-customization.patch`, rev 9).
- MDK critical count: **214 → 202**. The remaining 202 reproduce identically with the **unmodified upstream Ubuntu Dock** package (verified by staging the stock `50.26.04.8ubuntu` extension), so they are not GeniusROS-specific. Messages were not suppressed.

### 7.2 GVariant type mismatch
- Actual UPower D-Bus signatures verified: `ChargeCycles` is `i` (int32), `TimeToEmpty`/`TimeToFull` are `x` (int64).
- Bug: `g_variant_get_int64` was called on `ChargeCycles` (int32) in both production parsing and the fixture generator.
- Fixed to `g_variant_get_int32` and `g_variant_new_int32`. MDK production and simulated-hardware runs now show **0** GVariant criticals (previously 1 per run).

### 7.3 Mutter stack assertion
- `meta_window_set_stack_position_no_sync` assertion appears at most once per MDK run during overview window restacking. No GeniusROS patch calls any stacking API (`set_stack_position`, `restack`, `make_above`); it also appears with unmodified upstream Ubuntu Dock staged. Classified as MDK/upstream window-lifecycle behaviour, not a reproducible GeniusROS-specific regression. Animations were not disabled.

### 7.4 Network / WWAN
- Found an unpatched upstream `g_bus_get_sync` + `mm_manager_new_sync` pair in `cc-network-panel.c` causing the second 25 s timeout.
- Added tracked patch `geniusros-async-network-mm.patch`: single-flight async bus + `mm_manager_new`, attaches manager to an already-visible panel and re-adds mobile-broadband devices. WWAN was already single-flight async (`geniusros-async-wwan-init.patch`).
- After the fix, MDK shows **no** `cc-network-panel` ModemManager timeout; one WWAN service-activation attempt still times out once (ModemManager absent in WSL) but no longer blocks startup. ModemManager is not disabled globally; Wi-Fi/Ethernet/VPN handling remains native NetworkManager.

### 7.5 Responsive layout
- `AdwNavigationSplitView exceeds CcWindow height: requested 975 px, 640 px available` traced to the Hardware & Drivers subpage's non-scrolling content.
- Wrapped its content in `Gtk.ScrolledWindow` in the tracked blueprint patch. Warnings dropped from ~122 per run to ~0–2.

### 7.6 Remaining warnings (classified, no production changes)
- `style-dark.css` / `style-hc.css` deprecated: upstream Adwaita resources.
- GDM registration failure (`No display available`), missing `org.gnome.SessionManager`, Mesa EGL `fd -1` warnings: nested MDK/WSL environment limitations (no PAM/gdm session, software GL).
- No Secret Service activation timeout observed in the final runs.

### 7.7 Performance validation
Reported figures (cold 4987 ms, desktop 7317 ms, CC RSS 413648 KB, shell RSS 336532 KB) were **not reproducible** under current equivalent MDK conditions. Three consecutive runs: cold 2209/2798/2260 ms (median **2260**), desktop ready 2879/3477/2973 ms (median **2973**), CC RSS ~235740 KB, Shell RSS ~313284 KB. High variance is labelled MDK; no Phase 20 optimisation performed.

### 7.8 Validation status
- All 10 Control Center patches and 9 Shell patches apply with `--fuzz=0`; incremental builds clean.
- Repeated interactive MDK runs completed with no DING crash loop, no GVariant critical, no network-panel timeout, and minimal layout warnings.
- `docs/PHASE_19_VALIDATION_REPORT.md` records the results; changes committed at a logical checkpoint. No ISO rebuild performed for these corrections.

## 8. Brave / App Center / network indicators in MDK

- **Root cause:** MDK runs host GNOME Shell with an isolated `XDG_DATA_HOME`/`XDG_DATA_DIRS`; rootfs desktop files were never staged, and rootfs `/usr/bin` symlinks are absolute so they cannot resolve from the host session. Package installation in the rootfs therefore did not make apps visible in the MDK launcher.
- **Correction (`scripts/test-desktop-panel.sh`):** stage `brave-browser.desktop` and `org.gnome.Software.desktop` into the isolated applications dir with wrappers that point at rootfs files explicitly and keep `HOME`/XDG isolated; stage Brave/Software icons. App Center is labelled "GeniusROS App Center". No host browser was installed; no `--no-sandbox` or other insecure flags were added.
- **Interactive checks in a live MDK session:** `Gio.AppInfo.get_all()` in the isolated environment reports both `brave-browser.desktop` and `org.gnome.Software.desktop` as FOUND; the staged wrappers execute successfully (`Brave Browser 159.1.101.66`, `gnome-software 50.0`). MIME `text/html`, `http`, `https` defaults point to `brave-browser.desktop` in the rootfs override. Full pointer-click launch was not automated (AGENTS.md forbids brittle AT-SPI automation); visibility and executable resolution are verified.
- **Wi-Fi / network indicators:** NetworkManager in MDK reports `WIFI-HW=missing`, `WIFI=enabled`, `WWAN-HW=missing`, and only `eth0` (unmanaged) plus `lo`. Native GNOME Quick Settings network items are created from NM device toggles, so Wi-Fi controls are correctly absent; no GeniusROS code hides them. This is a confirmed WSL/MDK hardware limitation, not a production defect. Physical Wi-Fi/Ethernet/VPN/broadband behaviour remains Phase 25 validation.
- Phase 22 backlog: the 202 upstream Ubuntu Dock `st_widget_get_theme_node` criticals are recorded in AGENTS.md and are not re-investigated.
- AGENTS.md now includes the development-efficiency standards (targeted inspection, reuse of artifacts, bounded timeouts, no unnecessary rootfs/ISO rebuilds).

## 9. App Center launch correction

- **Symptom:** icon visible and `Gio.AppInfo` discovery succeeded (section 8), but clicking did not open a window.
- **Root causes found (in order):**
  1. Upstream desktop entry has `DBusActivatable=true`; the isolated MDK session has no `org.gnome.Software.service`, so GIO D-Bus activation failed and never used the staged `Exec` wrapper. The staged entry now sets `DBusActivatable=false`.
  2. Running the wrapper without `--version` aborted with `Failed to setup plugins: Error opening directory “/usr/lib/x86_64-linux-gnu/gnome-software/plugins-23”` — GNOME Software resolves plugins/resources through absolute `/usr` paths absent in the MDK host.
- **Correction:** the isolated wrapper now runs GNOME Software inside a `bwrap` user namespace with `--ro-bind "$RUNTIME_ROOTFS/usr" /usr`, which supplies the plugin dir, resources and libraries without modifying the host. No insecure launch flags were added.
- **Zorin OS reference (existing extraction):** Zorin ships stock upstream GNOME Software with `DBusActivatable` activation and its `10_gnome-software.gschema.override` for repo classification; GeniusROS keeps that native pattern in production and only alters the isolated MDK launch path. No Zorin assets were copied.
- **Interactive validation in a live MDK session:** `gio launch` of the staged desktop entry returned 0; `org.gnome.Software` owned its session-bus name; `org.freedesktop.DBus.Peer.Ping` returned `()`; introspection showed `org.gtk.Application` / `org.gtk.Actions` interfaces; `bwrap` + `gnome-software` processes remained alive. Pointer-click automation was not used (AGENTS.md), but the launch path used by the launcher was exercised end-to-end.
- No ISO rebuild, no host installation, no unrelated components changed.

## 10. App Center backends (Explore / Updates / PackageKit)

- **"No App Data Found" root cause:** with only rootfs `/usr` mapped, AppStream catalogue data under rootfs `/var/lib/swcatalog` and `/var/cache/app-info` was invisible (host `/var` was used instead). The isolated wrapper now also maps rootfs `/var` read-only. `appstreamcli status` inside the sandbox then reports Catalog XML 3, YAML 12 and distro iconsets.
- **"Updates: No Connection" root cause:** NetworkManager in WSL reports `disconnected/unknown` (eth0 unmanaged), and GNOME Software followed NM via the session bus. The wrapper sets `GIO_USE_NETWORK_MONITOR=netlink`; MDK logs then show `network status change: online [unmetered]`.
- **Backend plugin state:** filtered plugin set (PackageKit `.so` removed) loads `dpkg`, `appstream`, `os-release`, `icons`, `generic-updates` and related plugins; plugin setup succeeds. The private system bus has no services, so PackageKit is unavailable by design in MDK — no host package daemon is reachable and no host package transaction can occur.
- **bwrap audit:** rootfs `/usr` and `/var` are `ro-bind` (host paths hidden, writes fail EROFS); isolated HOME, XDG dirs, TMPDIR and XDG_RUNTIME_DIR are writable via a bind of the isolated home; `/run/dbus` host system bus is replaced by a private per-launch bus; session bus remains the MDK one. Snap plugin is not present in the rootfs build, so Snap backend is absent (native GNOME Software plugin set retained in production).
- **Transaction validation:** real package transactions are not safe in MDK and were not attempted. In the isolated runtime rootfs (chroot), `apt-get -s install hello` and `apt-cache policy hello` resolved correctly from the rootfs package lists, confirming package metadata/dependency state without writing the WSL host.
- **Zorin OS reference (reused):** Zorin ships stock upstream GNOME Software with PackageKit/Snap/Flatpak plugins and `10_gnome-software.gschema.override` repo classification — the same native production pattern GeniusROS uses; no Zorin assets were copied.
- **Remaining limitation:** Explore still reported "failed to get featured apps: no apps to show" in one targeted run despite catalogue data being visible; the private bus cannot provide live update metadata. This is an MDK backend limitation, not a production defect. Physical/production package operations remain Phase 25 validation.
- Repeated overlapping MDK launches caused intermittent early session exits; diagnostics were run with bounded timeouts and the backend evidence above comes from clean targeted runs. No ISO rebuild was performed.

## 11. Final Phase 19 Closure & Production App Center Checks

1. **Why Snap plugin was absent from production rootfs:** `gnome-software` (`50.0-1`) only `Suggests: gnome-software-plugin-snap` (not `Depends` or `Recommends`), and `manifests/minimal-packages.json` listed `snapd` (`2.78+ubuntu26.04`) and `gnome-software` (`50.0-1`) without `gnome-software-plugin-snap`. Consequently, `plugins-23/` in `build/runtime-rootfs` had `libgs_plugin_packagekit.so`, `libgs_plugin_appstream.so`, and `libgs_plugin_dpkg.so`, while `gnome-software-plugin-snap` remained `not-installed`.
2. **Production GNOME Software compatibility:** `gnome-software-plugin-snap` (`50.0-1`) in the Ubuntu `resolute` repository matches `gnome-software` (`50.0-1`), `snapd` (`2.78+ubuntu26.04`), `libsnapd-glib-2-1` (`1.72-0ubuntu3`), `packagekit` (`1.3.4-3ubuntu1.2`), and `appstream` (`1.1.2-1`). `manifests/minimal-packages.json` and `scripts/audit-runtime-rootfs.sh` now explicitly track `gnome-software`, `gnome-software-plugin-snap`, `packagekit`, and `appstream` (run `sudo chroot build/runtime-rootfs apt-get install -y gnome-software-plugin-snap` at the next rootfs/ISO update).
3. **MDK-only isolation confirmed:** Plugin filtering (`libgs_plugin_packagekit.so` and `libgs_plugin_snap.so` removed in `${ISOLATED_HOME}/gnome-software-plugins`), the private `dbus-daemon` system bus (`DBUS_SYSTEM_BUS_ADDRESS`), and `GIO_USE_NETWORK_MONITOR=netlink` exist strictly inside `scripts/test-desktop-panel.sh`'s `bwrap` wrapper and do not affect `build/runtime-rootfs`, `packages/`, or `patches/`.
4. **Reference findings reused (Zorin OS & Linux Mint):** Zorin OS ships stock upstream GNOME Software with PackageKit/AppStream/Snap plugins and `10_gnome-software.gschema.override` (`official-repos`, `free-repos`, `free-repos-url`, `review-server`), which GeniusROS already matches in `build/runtime-rootfs/usr/share/glib-2.0/schemas/10_gnome-software.gschema.override`. Linux Mint similarly keeps native APT/PackageKit backends without custom package daemons. No reference OS assets were copied or downloaded.
5. **Mandatory downstream validation:** Real application discovery, installation, removal, and updates (DEB/PackageKit, AppStream, and Snap) are recorded as mandatory **Phase 24 VirtualBox validation**, followed by **Phase 25 physical hardware validation**.
6. **Phase 19 status:** Closed. Ready for **Phase 20** (no unnecessary ISO rebuild performed).

## 12. Manual VirtualBox Live ISO Validation (Closure)

Manual VirtualBox live ISO testing confirmed:
- **Networking & Brave:** `enp0s3` managed automatically via Netplan (`01-network-manager-all.yaml`), DNS and default route active, and Brave opens graphically under AppArmor `brave` confinement (`geniusros-branding 0.1.15-dev`, no `--no-sandbox`).
- **App Center discovery & installs:** Search, Telegram Desktop, LocalSend, local DEB package installation, and application uninstallation all completed.
- **System update preparation:** Update metadata preparation succeeded; offline update completion remains pending **Phase 21/24 installed-system validation**.
- **App Center branding:** `geniusros-branding 0.1.16-dev` (`/usr/local/share/applications/org.gnome.Software.desktop`) + `gnome-software 50.0-1+geniusros1` provide consistent **GeniusROS App Center** branding without altering the working package-management backend.
