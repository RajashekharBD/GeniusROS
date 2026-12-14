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

## Workflow Rule (Phase 12+)
- Implement and verify **one feature at a time** before proceeding to the next.
- Phase 12 has not started yet.
