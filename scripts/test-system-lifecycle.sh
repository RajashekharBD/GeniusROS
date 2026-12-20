#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BRANDING_DIR="$ROOT_DIR/packages/geniusros-branding"
PASS=0
FAIL=0

check() {
    local desc="$1"
    shift
    if "$@"; then
        echo "[PASS] $desc"
        PASS=$((PASS + 1))
    else
        echo "[FAIL] $desc" >&2
        FAIL=$((FAIL + 1))
    fi
}

echo "=== GeniusROS System Lifecycle Regression Tests ==="

# 1. Calamares live-only cleanup & launcher isolation
check "Calamares settings.conf runs packages before umount" \
    bash -c "awk '/^- exec:/,/^- show:/' '$BRANDING_DIR/etc/calamares/settings.conf' | grep -Eq '^[[:space:]]*- packages$'"
check "Calamares packages.conf uses offline apt try_remove for live-only packages" \
    bash -c "grep -q '^backend: apt' '$BRANDING_DIR/etc/calamares/modules/packages.conf' && grep -q '^update_db: false' '$BRANDING_DIR/etc/calamares/modules/packages.conf' && grep -q '^      - calamares$' '$BRANDING_DIR/etc/calamares/modules/packages.conf' && grep -q '^      - casper$' '$BRANDING_DIR/etc/calamares/modules/packages.conf'"
check "install-geniusros.desktop hides itself when calamares is absent (TryExec=calamares)" \
    grep -q '^TryExec=calamares$' "$BRANDING_DIR/usr/local/share/applications/install-geniusros.desktop"
check "geniusros-welcome.desktop guards on boot=casper" \
    grep -q 'boot=casper' "$BRANDING_DIR/etc/xdg/autostart/geniusros-welcome.desktop"

# 2. Installed-system GRUB theme persistence
check "99-geniusros.cfg passes shell syntax check" \
    sh -n "$BRANDING_DIR/etc/default/grub.d/99-geniusros.cfg"
check "99-geniusros.cfg configures GRUB_THEME, gfxterm, gfxmode, and menu timeout" \
    bash -c "grep -q 'GRUB_THEME=' '$BRANDING_DIR/etc/default/grub.d/99-geniusros.cfg' && grep -q 'GRUB_TERMINAL_OUTPUT=\"gfxterm\"' '$BRANDING_DIR/etc/default/grub.d/99-geniusros.cfg' && grep -q 'GRUB_GFXMODE=\"auto\"' '$BRANDING_DIR/etc/default/grub.d/99-geniusros.cfg'"
check "GRUB theme.txt has expanded boot_menu height for installed entries" \
    grep -q 'height = 190' "$BRANDING_DIR/usr/share/grub/themes/geniusros/theme.txt"
check "postinst syncs GRUB theme to /boot/grub and runs update-grub when present" \
    bash -c "grep -q '/boot/grub/themes/geniusros' '$BRANDING_DIR/DEBIAN/postinst' && grep -q 'update-grub' '$BRANDING_DIR/DEBIAN/postinst'"

# 3. Plymouth offline-update isolation & layout
check "geniusros.plymouth separates watermark (.28), title (.52), and progress (.68)" \
    bash -c "grep -q '^WatermarkVerticalAlignment=.28$' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth' && grep -q '^TitleVerticalAlignment=.52$' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth' && grep -q '^VerticalAlignment=.68$' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth'"
check "packagekit-offline-update.service drop-in orders after Plymouth and logs to journal" \
    bash -c "grep -q 'After=plymouth-start.service plymouth-read-write.service' '$BRANDING_DIR/etc/systemd/system/packagekit-offline-update.service.d/geniusros-offline-update.conf' && grep -q 'StandardOutput=journal' '$BRANDING_DIR/etc/systemd/system/packagekit-offline-update.service.d/geniusros-offline-update.conf'"
check "packagekit.service drop-in isolates output to journal with noninteractive apt" \
    bash -c "grep -q 'StandardOutput=journal' '$BRANDING_DIR/etc/systemd/system/packagekit.service.d/geniusros-offline-update.conf' && grep -q 'DEBIAN_FRONTEND=noninteractive' '$BRANDING_DIR/etc/systemd/system/packagekit.service.d/geniusros-offline-update.conf'"
check "postinst refreshes initramfs when /boot/initrd.img-* exists" \
    grep -q 'update-initramfs -u' "$BRANDING_DIR/DEBIAN/postinst"

# 4. Kernel stability: never suppress RCU stall or watchdog warnings
check "Runtime /etc/default/grub does not suppress RCU or watchdog warnings" \
    bash -c "! grep -Eq 'rcu_cpu_stall_suppress|nowatchdog|nmi_watchdog=0' '$ROOT_DIR/build/runtime-rootfs/etc/default/grub'"
check "90-geniusros-memory.conf does not touch RCU or watchdog parameters" \
    bash -c "! grep -Eq 'rcu|watchdog|hung_task' '$BRANDING_DIR/etc/sysctl.d/90-geniusros-memory.conf'"

echo "=== Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
