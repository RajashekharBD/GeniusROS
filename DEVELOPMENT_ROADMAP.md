# GeniusROS Development Roadmap

## Phase 01: Project Initialization (Completed)
- Clean workspace, fresh Git repository (`main`, `develop`), directory structure, legacy audit, and foundational documentation.

## Phase 02: Architecture & Legal Compliance (Completed)
- System component inventory, component classification, license/trademark compliance, and build/testing/security architecture.

## Phase 03: Minimal Ubuntu Foundation (Completed)
- Architecture corrections, foundation method selection (`mmdebstrap`), minimal package manifest, installer evaluation (`calamares`), and resource budgeting.

## Phase 03: Upstream Source & Patch Workflow
- Establish reproducible `apt-get source` / `quilt` / `dpkg-buildpackage` workflows and upstream patch tracking.

## Phase 04: Core Desktop Customization
- Apply minimal, targeted upstream customizations (shell, dock, panel, theming, gestures) without redundant extensions.

## Phase 05: Hardware & System Integration
- Integrate only necessary system/hardware tools with proper PolicyKit boundaries and hardware compatibility.

## Phase 06: Production Debian Packaging & Testing
- Build signed `.deb` packages, validate in isolated environments, and test actual production packages.

## Phase 07: Reproducible ISO & Release
- Build and validate bootable Ubuntu 26.04 LTS ISO (UEFI/BIOS, live session, installer, hardware matrix).

## Phase 09 / 09.1: Native Ubuntu Dock Customization & Behavior (Completed — `phase-09.1-checkpoint`)
- Floating dock, margins, corner radius, spacing/padding, background color & opacity, border width & color, hover magnification/lift/duration, auto-hide, intellihide, fullscreen edge reveal, and independent reset controls (`gnome-shell-ubuntu-extensions 50.26.04.8ubuntu+geniusros7`).

## Phase 10: Native Floating Top Panel (Completed — `phase-10-checkpoint`)
- Native GNOME Shell floating panel customization (`gnome-shell 50.1-0ubuntu1.5+geniusros4`, `gnome-control-center 1:50.3-0ubuntu0.3+geniusros9`, `geniusros-branding 0.1.1-dev`) with all 18 settings verified in MDK and VirtualBox ISO testing.
- Fixed Control Center delayed-apply bug (`g_settings_delay` on `gnome_shell_settings`) with a dedicated immediate-mode `geniusros_panel_settings` instance.
- Fixed `prepare-runtime-rootfs.sh` branding exclusion bug (`! -name "*-dev_*"` -> `! -name "gnome-control-center-dev_*"`), added `update-initramfs -u` and post-install guards, and expanded `audit-runtime-rootfs.sh` (`PASS=45 WARNING=0 FAIL=0`).
- Added `G_RESOURCE_OVERLAYS` development workflow in `scripts/test-desktop-panel.sh`.
- See [docs/PHASE_10_CHECKPOINT.md](docs/PHASE_10_CHECKPOINT.md) for full details.

## Phase 11: Native Quick Settings Customization (Completed — `phase-11-checkpoint`)
- Native GNOME Shell Quick Settings customization (`gnome-shell 50.1-0ubuntu1.5+geniusros5`, `gnome-control-center 1:50.3-0ubuntu0.3+geniusros10`) with all 21 settings verified in MDK and VirtualBox ISO testing.
- Preserved Dock (`+geniusros7`), Top Panel (`+geniusros4`/`+geniusros10`), and branding (`0.1.1-dev`) with runtime audit `PASS=45 WARNING=0 FAIL=0`.
- See [docs/PHASE_11_CHECKPOINT.md](docs/PHASE_11_CHECKPOINT.md) for full details.

## Phase 12–18 (Completed — see Git history)
- Phase 12.1+: additional Control Center subpages (`docs/native-customization-guide.md` §12).
- Phase 15+: mandatory UI/UX and performance gate (`docs/feature-validation-checklist.md` §7).
- Phase 17.1: GRUB v5 theme, Plymouth spinner frames, branding 0.1.10 (VBox-validated).
- Phase 18: Hardware and Drivers subpage, fingerprint PAM enablement, GeniusROS App Center (branded GNOME Software).

## Workflow Rule (Phase 12+)
- Implement and verify **one feature at a time** before proceeding to the next.
- Verify previously implemented functionality instead of implementing duplicate features.
- All source changes stay as tracked native patches under `patches/<package>/`; `source/` remains clean.
- Physical hardware validation is tracked in **Phase 25**, not in MDK phases.

## Phase 19: Hardware and System Management (Completed)
Integrates recommendations **R1–R6, R10, R17** from the consolidated register:
- **R1** Capability-gated hardware detection: never show controls or values for absent/virtual hardware; distinguish physical vs synthetic devices (completed/verified).
- **R2** Accurate battery information and **safe battery charge thresholds**: health = full/design × 100, wear, never default health to 100%; threshold writes validated (start < end, 0–100, end reset first), Polkit-gated, sysfs capability gate only.
- **R3** GPU detection and switching plus **Driver Manager state classification**: recommended / alternative / manually-installed / no-driver / free-vs-proprietary; safe driver switching with dependency and availability checks.
- **R4** Per-application dedicated GPU launch via standard `__NV_PRIME_RENDER_OFFLOAD` / `__GLX_VENDOR_LIBRARY_NAME` environment; `prime-select` remains authoritative.
- **R5** Isolated hardware simulation: explicitly enabled test fixture, isolated from production, never on by default.
- **R6** Fingerprint integration: verify fprintd / libpam-fprintd / libfprint-2-tod1 enroll/list/delete parity.
- **R10** GeniusROS App Center: verify branded GNOME Software plus Zorin-style `official-repos`/`free-repos` classification.
- **R17** Fan and thermal management: read-only capability-gated hwmon/nvidia-smi telemetry; verify thermald enablement; no PWM/EC writes.
- Also complete: Wi-Fi, Bluetooth and network management; complete Quick Settings integration; **Brave as the only default browser**.
- Preserve all previously implemented functionality; do not rebuild the ISO unnecessarily.

## Phase 20: Performance, Gaming and Adaptive Resource Management (Completed)
Integrates **R7, R8, R9**:
- **R7** Transparent Huge Pages policy (`madvise` baseline, `always` only in performance mode).
- **R8** ZRAM compression/sizing (`zstd`, `min(ram/2, 16 GiB)`) and memory/swap management.
- **R9** GameMode and optional MangoHud integration; CPU/GPU resource management, adaptive profiles, gaming latency, background resource management.
- **All performance changes require controlled before/after benchmarks** (Sysprof/Perf/Hyperfine), repeated runs, and results labelled MDK / VirtualBox / physical hardware (AGENTS.md §7).

## Phase 21: Installer (Completed)
Integrates **R20**:
- Native installation workflow, partitioning and storage management, encryption options, dual-boot compatibility, first-boot setup, recovery-compatible filesystem/partition architecture.
- Do not force encryption without user choice and recovery provisions.

## Phase 22: System-wide Customization and Optimization (Implementation Complete at `0fd2bf0` — VBox runtime checks carried into Phase 24)
Integrates **R11, R14, R16, R18**:
- **R11** Camera/microphone status indicators, notification and power affordances, professional consistent UI/UX, desktop customization.
  - **Proposed default appearance:** **macOS-inspired GeniusROS Signature**, with **Windows-inspired** and **minimal** desktop presets evaluated as alternatives.
- **R14** GRUB/Plymouth refinement and boot media verification (boot-tested in VBox).
- **R16** Native Mutter settings (attach-modal-dialogs, edge-tiling, dynamic-workspaces, workspaces-only-on-primary).
- **R18** Selective PGO/LTO investigation with measurable evidence only; never global `-O3`/`-march=native`.
- System-wide responsiveness; keep zstd ISO compression.

## Phase 23: System Recovery, Backup & Update Reliability (Implementation Complete — pending `dev-build-gcc.sh` & Phase 24 VBox validation)
Evaluates **R12, R13, R15, R19** according to readiness:
- **R12/R13** Reliable recovery, safe restore points and rollback (`geniusros-recovery`, `geniusros-boot-health.service`, `90-geniusros-kernel-retention`, `95-geniusros-snapshot`, Control Center Recovery subpage).
- **R15** Signed release checksums (`scripts/sign-release.sh` -> `SHA256SUMS` + `SHA256SUMS.asc`).
- **R19** Secure package/update infrastructure (`99-geniusros-pin`, `update-channel.conf`) and production ISO generation.
- Do not introduce incomplete recovery mechanisms or promise rollback without end-to-end validation.

## Phase 24: VirtualBox End-to-End Validation (In Progress)
- Full live-ISO and installed-system validation in VirtualBox before physical hardware testing:
  - **App Center (GNOME Software):** real application discovery, installation, removal, and updates across DEB (PackageKit), AppStream, and Snap (`gnome-software-plugin-snap`).
  - Boot experience (GRUB/Plymouth), networking, Brave browser defaults, and Control Center settings persistence.

## Phase 25: Physical Hardware Validation (Not Started)
- All GPU switching, fingerprint, battery threshold, thermal/fan, Wi-Fi/Bluetooth, gaming behaviour, and real package/Snap transactions on bare metal must be validated on real hardware; MDK results are not hardware truth.
