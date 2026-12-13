# GeniusROS Architecture

## Foundation

- **Base OS:** Ubuntu 26.04 LTS (minimal package-based foundation).
- **Packaging:** Production `.deb` packages built from tracked upstream sources and minimal custom components.
- **Isolation:** Development and testing occur in isolated environments (`staging/`, nested Wayland/DevKit sessions, chroots/containers) without modifying the host system.

## Architectural Approach

1. **Minimal Base:** Start from a minimal Ubuntu 26.04 LTS package set and add only what is required.
2. **Upstream-First Customization:** Patch existing upstream source packages (e.g., `gnome-shell`, `gnome-shell-ubuntu-extensions`) via tracked patches rather than building parallel replacements.
3. **No Redundant Components:** Avoid shipping duplicate docks, panels, or settings backends.
4. **Clean Separation of Concerns:**
   - `patches/` — Minimal, versioned patches against upstream sources.
   - `packages/` — Debian packaging metadata and GeniusROS-specific packages.
   - `branding/` — System identity, themes, and visual assets.
   - `iso/` — Reproducible live/installer ISO configuration.
   - `scripts/` & `tests/` — Deterministic build and validation tooling.
