# Boot Architecture

1. **UEFI & Secure Boot:** `shim-signed` + `grub-efi-amd64-signed` + signed Ubuntu kernel (`linux-image-generic`).
2. **Legacy BIOS:** `grub-pc-bin` hybrid ISO boot via `xorriso`.
3. **Boot Splash:** `plymouth` with GeniusROS theme configuration (no C source fork).
4. **Live Session:** `casper` mounting `filesystem.squashfs` with live user session and `calamares` desktop launcher.
5. **Display Manager:** `gdm3` launching the GeniusROS GNOME Wayland session.
