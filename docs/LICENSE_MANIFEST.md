# License Manifest

| Component | License | Source Obligation |
| :--- | :--- | :--- |
| **Linux Kernel (`linux`)** | GPL-2.0-only | Unmodified Ubuntu binary; Ubuntu archive provides source. |
| **GNOME Shell (`gnome-shell`)** | GPL-2.0-or-later | Modified: must publish corresponding `.dsc` + `.tar.*` + patches. |
| **Ubuntu Extensions (`gnome-shell-ubuntu-extensions`)** | GPL-2.0-or-later / GPL-3.0-or-later | Modified: must publish corresponding `.dsc` + `.tar.*` + patches. |
| **Mutter (`mutter`)** | GPL-2.0-or-later | Unmodified. |
| **GNU GRUB (`grub2`)** | GPL-3.0-or-later | Configuration/theme only; unmodified binary. |
| **Plymouth (`plymouth`)** | GPL-2.0-or-later | Theme config only; unmodified binary. |
| **Nautilus (`nautilus`)** | GPL-3.0-or-later | Unmodified. |
| **GTK3 / GTK4 / Libadwaita** | LGPL-2.1-or-later | Unmodified. |
| **Mesa / PipeWire / Wayland** | MIT | Unmodified. |
| **Calamares** | GPL-3.0-or-later | Configuration/branding only; unmodified binary. |
| **Proprietary NVIDIA Drivers** | NVIDIA Proprietary | **Not bundled in Git or GeniusROS `.deb`s.** Installed optionally via Ubuntu `restricted` repo (`Recommends:` / `ubuntu-drivers`). |
| **Linux Firmware (`linux-firmware`)** | Redistributable / Proprietary | **Not bundled in GeniusROS `.deb`s.** Sourced from Ubuntu `main`/`restricted` repositories. |
| **Fonts, Icons, Wallpapers** | OFL-1.1 / CC-BY-SA / GPL | Verify each asset's license in `branding/` before inclusion. |
