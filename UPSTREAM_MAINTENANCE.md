# GeniusROS Upstream Maintenance

## Versioning Policy
- Modified upstream Debian packages use `<upstream_version>+geniusros<N>` (e.g., `50.26.04.8ubuntu+geniusros1`) so they sort cleanly above upstream without artificial epochs.
- APT pinning (`/etc/apt/preferences.d/`) protects GeniusROS-patched packages from accidental overwrite while allowing normal Ubuntu security updates for all other packages.

## Patch Tracking
- All modifications to upstream sources are stored as clean, minimal, documented patches in `patches/` rather than untracked direct edits.
- Rebase/refresh workflow:
  1. Fetch updated upstream Ubuntu source package.
  2. Apply tracked patches from `patches/` and resolve any conflicts.
  3. Increment `+geniusros<N>` in `debian/changelog`.
  4. Rebuild `.deb` packages in an isolated environment and run validation tests.
