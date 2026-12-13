# System Component Inventory

Audited on the development host (`Ubuntu 26.04.1 LTS`, codename `resolute`, kernel `7.0.0-48-generic`).

> **Note:** **Installed** reflects the current development host. **Target Image** reflects the planned minimal Ubuntu 26.04 LTS (`resolute`) package-based target.

| Component | Binary Package | Installed Version | Repo Candidate | Source Package | License |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **OS Base** | `base-files` / `ubuntu-desktop-minimal` | `1.570.4` | `1.570.4` | `ubuntu-meta` | GPL-2.0+ / Various |
| **Linux Kernel** | `linux-image-7.0.0-48-generic` | `7.0.0-48.48` | `7.0.0-48.48` (`linux-image-generic`) | `linux-signed` / `linux` | GPL-2.0-only |
| **GNOME Shell** | `gnome-shell` | `50.1-0ubuntu1.5` | `50.1-0ubuntu1.5` | `gnome-shell` | GPL-2.0-or-later |
| **Mutter** | `mutter-common` | `50.1-0ubuntu2.6` | `50.1-0ubuntu2.6` | `mutter` | GPL-2.0-or-later |
| **GNU GRUB** | `grub-common` | `2.14-2ubuntu2.1` | `2.14-2ubuntu2.1` | `grub2` | GPL-3.0-or-later |
| **Plymouth** | `plymouth` | `24.004.60+git20250831.4a3c171d-0ubuntu8` | `24.004.60+git20250831.4a3c171d-0ubuntu8` | `plymouth` | GPL-2.0-or-later |
| **GDM** | `gdm3` | `50.3-0ubuntu0.2` | `50.3-0ubuntu0.2` | `gdm3` | GPL-2.0-or-later |
| **Ubuntu Dock / Ext** | `gnome-shell-ubuntu-extensions` | `50.26.04.8ubuntu` | `50.26.04.8ubuntu` | `gnome-shell-ubuntu-extensions` | GPL-2.0+ / GPL-3.0+ |
| **GNOME Control Center** | `gnome-control-center` | `1:50.3-0ubuntu0.3` | `1:50.3-0ubuntu0.3` | `gnome-control-center` | GPL-2.0-or-later |
| **Nautilus** | `nautilus` | `1:50.2.2-0ubuntu0.2` | `1:50.2.2-0ubuntu0.2` | `nautilus` | GPL-3.0-or-later |
| **GTK3** | `libgtk-3-0t64` | `3.24.52-0ubuntu1` | `3.24.52-0ubuntu1` | `gtk+3.0` | LGPL-2.1-or-later |
| **GTK4** | `libgtk-4-1` | `4.22.4+ds-0ubuntu0.2` | `4.22.4+ds-0ubuntu0.2` | `gtk4` | LGPL-2.1-or-later |
| **Libadwaita** | `libadwaita-1-0` | `1.9.1-0ubuntu0.2` | `1.9.1-0ubuntu0.2` | `libadwaita-1` | LGPL-2.1-or-later |
| **Mesa** | `libgl1-mesa-dri` | `26.2.4-1ubuntu1~26.04.1` | `26.2.4-1ubuntu1~26.04.1` | `mesa` | MIT |
| **PipeWire** | `pipewire` | `1.6.2-1ubuntu1.3` | `1.6.2-1ubuntu1.3` | `pipewire` | MIT |
| **NetworkManager** | `network-manager` | `1.54.3-2ubuntu3.2` | `1.54.3-2ubuntu3.2` | `network-manager` | GPL-2.0-or-later |
| **Wayland** | `libwayland-server0` / `libwayland-client0` | `1.24.0-2` | `1.24.0-2` | `wayland` | MIT |
| **APT** | `apt` | `3.2.2ubuntu0.1` | `3.2.2ubuntu0.1` | `apt` | GPL-2.0-or-later |
| **DPKG** | `dpkg` | `1.23.7ubuntu1` | `1.23.7ubuntu1` | `dpkg` | GPL-2.0-or-later |
| **Installer (Target)** | `calamares` (or `ubuntu-desktop-bootstrap`) | `(none)` | `3.3.14-0ubuntu25.26.04.1` | `calamares` | GPL-3.0-or-later |
