# Installer Evaluation

Comparison of **Ubuntu Desktop Bootstrap / Subiquity** vs **Calamares** for GeniusROS:

| Criterion | Ubuntu Desktop Bootstrap / Subiquity | Calamares (`3.3.14-0ubuntu25.26.04.1`) |
| :--- | :--- | :--- |
| **GNOME Integration** | Native GTK/Flutter-style Ubuntu integration | Qt6/Kirigami-based (runs on GNOME Wayland/XWayland) |
| **Installation Reliability** | High on standard Ubuntu ISOs; tightly coupled to `snapd` | High; mature, modular Python/C++ jobs (`unpackfs`, `fstab`, `grubcfg`) |
| **UEFI & BIOS** | Supported | Supported |
| **Secure Boot** | Native Ubuntu `shim-signed` integration | Supported via `grubcfg` + `shim-signed` |
| **NVIDIA Drivers** | Built-in proprietary driver toggle | Supported via custom `packages` / `shellprocess` module |
| **Offline Installation** | Supported (squashfs copy) | Supported (`unpackfs` squashfs copy) |
| **Disk Partitioning / Dual Boot / Encryption** | Guided + manual + ZFS/LUKS | Guided + manual + LUKS + `os-prober` dual boot |
| **OEM Installation** | Supported | Supported (`oem` module) |
| **Branding** | Hardcoded Ubuntu/Canonical assets unless forked | Declarative QML/CSS branding (`branding.desc`) |
| **Maintenance & Licensing** | GPL-3.0; heavy snap/Flutter build chain | GPL-3.0-or-later; packaged directly in Ubuntu `resolute` APT |

## Decision
**Calamares** is selected as the primary installer candidate for GeniusROS **because** it is modular, `.deb`-packaged (no snapd dependency in minimal rootfs), supports offline `unpackfs` + LUKS + dual-boot + UEFI/BIOS, and allows clean GeniusROS branding without forking a Flutter/snap codebase. Final validation will occur in VirtualBox during ISO testing.
