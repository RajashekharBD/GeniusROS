# Component Architecture Classification

Every system component is classified into one of four categories:
- **A. Retain unchanged**
- **B. Customize existing configuration**
- **C. Modify existing upstream source**
- **D. Develop new functionality only where necessary**

| Component | Classification | Rationale |
| :--- | :--- | :--- |
| **Linux Kernel (`linux-signed`)** | **A — Retain unchanged** | Preserves Ubuntu hardware compatibility, DKMS, and security updates. |
| **Mutter (`mutter`)** | **A — Retain unchanged** | Core Wayland compositor; avoid patching C source to preserve stability and updates. |
| **Nautilus (`nautilus`)** | **A — Retain unchanged** | Use native file manager; visual polish via GTK CSS/theming rather than C forks. |
| **GTK3 / GTK4 / Libadwaita** | **A — Retain unchanged** | Standard toolkits; customize appearance via CSS/theme/GSettings. |
| **Mesa / PipeWire / NetworkManager / Wayland** | **A — Retain unchanged** | Core graphics, audio, networking, and display protocols. |
| **APT / DPKG** | **A — Retain unchanged** | Standard Debian/Ubuntu package management. |
| **GNOME Control Center** | **A — Retain unchanged** | Retain native system settings panels; no C fork. |
| **GNU GRUB (`grub2`)** | **B — Customize configuration** | Custom theme, timeout, and boot menu branding via `/etc/default/grub` and theme assets. |
| **Plymouth (`plymouth`)** | **B — Customize configuration** | Custom boot splash theme package without modifying Plymouth C source. |
| **GDM (`gdm3`)** | **B — Customize configuration** | Custom session desktop file (`geniusros.desktop`), greeter branding, and GSettings overrides. |
| **Ubuntu Dock (`gnome-shell-ubuntu-extensions`)** | **C — Modify upstream source** | Customize `subprojects/dash-to-dock` directly inside `gnome-shell-ubuntu-extensions` so only **one** dock implementation is shipped. |
| **GNOME Shell (`gnome-shell`)** | **C — Modify upstream source (minimal)** | Minimal tracked patches only where CSS/GSettings cannot achieve required shell chrome/behavior. |
| **Installer (`calamares`)** | **B — Customize configuration** | Configure Calamares branding, partition defaults, and OEM/live-session hooks. |
| **GeniusROS Hardware & Settings Hub** | **D — Develop new (minimal)** | Lightweight GTK4/Libadwaita hub + PolicyKit helpers only for features absent from Ubuntu/GNOME (e.g., fan/battery thresholds, PRIME/gaming profiles). |
