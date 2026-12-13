# GeniusROS

**Windows convenience, macOS elegance, Linux power.**

GeniusROS is a clean-restart Linux desktop operating system built on **Ubuntu 26.04 LTS**, designed around a minimal package-based foundation, upstream-first customization, and reproducible Debian packaging.

## Documentation

- [Project Vision](PROJECT_VISION.md)
- [Architecture](ARCHITECTURE.md)
- [Development Principles](DEVELOPMENT_PRINCIPLES.md)
- [Development Roadmap](DEVELOPMENT_ROADMAP.md)
- [Legacy Feature Inventory](LEGACY_FEATURE_INVENTORY.md)
- [Lessons Learned](LESSONS_LEARNED.md)
- [License Compliance](LICENSE_COMPLIANCE.md)
- [Upstream Maintenance](UPSTREAM_MAINTENANCE.md)

## Repository Structure

```text
GeniusROS/
├── branding/    # Visual assets, system identity, and themes
├── docs/        # Design specifications and compliance records
├── iso/         # ISO build configuration and live-session assets
├── packages/    # Debian packaging definitions and custom packages
├── patches/     # Tracked upstream source patches
├── scripts/     # Build, validation, and isolated testing scripts
└── tests/       # Automated verification and integration tests
```

## Branching Strategy

- `main` — Stable, verified milestones.
- `develop` — Active integration and feature development.
