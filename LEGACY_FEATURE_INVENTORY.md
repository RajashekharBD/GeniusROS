# Legacy Feature Inventory (`MyOS-Legacy`)

Read-only audit of `/home/rajashekhar/MyOS-Legacy` (reference only).

## Desktop & Shell Components
- **Floating Taskbar (`rajos-dock@rajos.local`):** Customized `dash-to-dock` from `gnome-shell-ubuntu-extensions` with 4-edge margins, dynamic theming, hover animations, and GTK4 preferences.
- **Top Panel (`rajos-panel@rajos.local`):** Custom extension styling `Main.panel` / `panelBox` via `St.Theme` with rounded corners.
- **Quick Settings (`rajos-quick-settings@rajos.local`):** Custom extension styling native `quickSettings` with split-pill and accent styling.
- **Notifications (`geniusros-notifications@geniusros.local`):** Custom extension styling `dateMenu` and `Main.messageTray._bannerBin`.
- **Gestures & Shortcuts (`geniusros-gestures@geniusros.local`):** Wayland touchpad swipe gestures and Windows-style keyboard shortcuts.
- **Window Theme (`packaging/window-theme/gtk.css`):** GTK3/GTK4 CSS and `button-layout` overrides for right-side circular traffic-light window controls.

## Control Center & Hardware Tools
- **GeniusROS Control Center (`geniusros-control-center`):** GTK4/Libadwaita app with Overview, About, and deep links to `gnome-control-center` panels.
- **Driver Manager:** Read-only `lspci`, sysfs drivers, `ubuntu-drivers`, `fwupdmgr`.
- **Fingerprint Auth:** Read-only `fprintd` D-Bus integration.
- **Performance Center:** `/proc` monitoring, 60s graphs, multi-GPU, `hwmon` sensors.
- **Fan Control:** DMI, `acpi/platform_profile`, `hwmon` PWM, PolicyKit helper (`org.geniusros.fancontrol.policy`).
- **Battery & Charging:** `/sys/class/power_supply/` thresholds, PolicyKit helper (`org.geniusros.battery.policy`).
- **GPU & Gaming Center:** Multi-GPU / `nvidia-smi` / PRIME mode detection, PolicyKit helper (`org.geniusros.gpu.policy`), PRIME render offload.

## Packaging, Branding & ISO
- **Branding & Identity:** `branding/`, `packaging/system-id/`, `99_geniusros-desktop.gschema.override`, Plymouth/GRUB/GDM assets.
- **Debian Packaging:** `scripts/build-packages.sh`, `scripts/validate-packages.sh`, local APT repo (`packaging/apt/`), `+geniusros1` version suffix.
- **ISO Tooling:** `scripts/build-iso.sh`, `scripts/validate-iso.sh`, `packaging/installer/`.
