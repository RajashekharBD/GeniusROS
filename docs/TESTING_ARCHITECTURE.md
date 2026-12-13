# Testing Architecture

## Core Rule
**Test actual production `.deb` packages**, never substitute development scripts or un-packaged extensions.

## Testing Tiers
1. **Package Validation (`lintian` & `dpkg`):**
   - Run `lintian` on all `.deb` and `.changes` files.
   - Verify clean install, upgrade, and removal inside a throwaway `resolute` chroot.
2. **Nested Wayland / DevKit Session:**
   - Test shell/dock `.deb`s in an isolated `dbus-run-session -- gnome-shell --devkit --wayland` session.
3. **Production-Equivalent VirtualBox Testing:**
   - Use **VirtualBox** as the primary production runtime testing environment (do not assume nested KVM acceleration is available).
   - Boot the generated ISO / installed VDI/VMDK image in VirtualBox (UEFI + BIOS) to verify GDM, GNOME Shell, dock, Control Center, installer, and upgrade/rollback paths.
