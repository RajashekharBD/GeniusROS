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
