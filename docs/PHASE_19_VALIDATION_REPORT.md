# Phase 19 — Consolidated Validation Report

Date: 2026-12-18
Commit: `e97ba83 feat(phase19): safe charge thresholds, driver states, GPU offload, isolated fixture`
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

## 3. Validation results

- All 9 patches apply with `--fuzz=0`; incremental Control Center build clean (no warnings).
- MDK production mode: `battery model='Microsoft Hyper-V Virtual Battery' virtual=1 ... health='Unavailable — virtual battery'`, `0 GPU(s), no PRIME controls`, `nvidia-smi details added`, **0** Control Center CRITICALs, **0** GVariant criticals, DING launched once, no DING Desktop error loop.
- MDK fixture mode: `simulated battery fixture loaded`, `virtual=0 design=50.00 full=38.15 health='76.3% health · 23.7% wear'`, **0** Control Center CRITICALs, no real hardware writes performed.
- Stability fixes preserved: dedicated hardware `GCancellable`, deterministic patch order, isolated HOME/XDG dirs, Nautilus session env, GVariant object-path formats.

## 4. Not validated / pending (not claimed complete)

- **Brave as the only default browser**: capability-gated defaults configuration added to `scripts/fix-runtime-desktop.sh`, but `brave-browser` is **not provisioned** in the current runtime rootfs. Full requirement needs a packaging decision and one controlled ISO build (Phase 23 infrastructure). This is the only unresolved Phase 19 blocker.
- **Charge threshold writes / GPU mode switching / per-app offload execution**: code-complete but cannot be exercised in MDK (virtual battery lacks threshold support; switcheroo reports 0 GPUs). Require Phase 25 physical hardware validation.
- **Fan controls**: intentionally not exposed (no safe generic interface) — capability-gated read-only telemetry only.
- **thermald**: not installed in current rootfs; enablement to be verified on real hardware (Phase 25).
- **MDK vs physical**: all results above are MDK; none are presented as hardware truth.

## 5. Changes persisted

- Source changes: only tracked native patches (`patches/gnome-control-center/geniusros-hardware-drivers.patch`) and build scripts; `source/` clean.
- Roadmap and register updated; AGENTS.md gained permanent hardware-safety and fixture rules.
- No ISO rebuild performed (per instruction); no unrelated packages rebuilt.
- Commit `e97ba83` contains all validated changes.

## 6. Phase 20 not started

Performance/gaming work (R7/R8/R9) remains deferred to Phase 20 with mandatory controlled benchmarks. Phase 19 is complete except for the Brave packaging blocker noted above; no further Phase 19 changes made in this session.
