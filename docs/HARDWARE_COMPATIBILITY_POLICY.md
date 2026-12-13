# Hardware Compatibility Policy

1. **Kernel & Firmware:** Use unmodified Ubuntu `linux-image-generic` (`7.0.0-48.48`), `linux-firmware`, `intel-microcode`, and `amd64-microcode`.
2. **Graphics & NVIDIA:** Ship open-source `mesa` (`libgl1-mesa-dri`) by default; support proprietary NVIDIA drivers via `ubuntu-drivers-common` / `nvidia-prime` / `switcheroo-control` without bundling proprietary binaries in Git.
3. **Power, Audio & Networking:** Retain `pipewire`, `wireplumber`, `network-manager`, `wpasupplicant`, `bluez`, `power-profiles-daemon`, and `upower`.
4. **Verification Rule:** Do not claim hardware compatibility (e.g., specific Wi-Fi, GPU, or fingerprint hardware) without documented test results.
