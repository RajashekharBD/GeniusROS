# Package Selection Policy

Packages in `manifests/minimal-packages.json` are classified into four tiers:

- **`REQUIRED`**: Essential for boot, kernel, systemd, APT/DPKG, Wayland/GNOME Shell, networking, audio, and core desktop usability. Never omitted.
- **`RECOMMENDED`**: Hardware compatibility, firmware, microcode, power management, printing, accessibility, and security updates. Included by default; never blindly stripped.
- **`OPTIONAL`**: Nice-to-have utilities or specialized hardware support (e.g., `fprintd`, `nvidia-driver-*` via `ubuntu-drivers-common`). Installed on demand or via hardware detection.
- **`EXCLUDED`**: Bloat, redundant extensions, snap-only desktop bloat where native `.deb` equivalents exist, or duplicate components (e.g., standalone `rajos-dock`).

## Dependency & Hardware Audit Rule
No `RECOMMENDED` package may be removed without documenting its hardware or functional impact.
