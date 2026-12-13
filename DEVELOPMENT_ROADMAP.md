# GeniusROS Development Roadmap

## Phase 01: Project Initialization (Current)
- Clean workspace, fresh Git repository (`main`, `develop`), directory structure, legacy audit, and foundational documentation.

## Phase 02: Minimal OS Foundation Investigation
- Evaluate minimal Ubuntu 26.04 LTS package sets, core system services, and desktop dependencies.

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
