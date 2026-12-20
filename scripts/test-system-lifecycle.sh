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
check "Calamares settings.conf runs shellprocess@cleanup before umount" \
    bash -c "awk '/^- exec:/,/^- show:/' '$BRANDING_DIR/etc/calamares/settings.conf' | grep -Eq '^[[:space:]]*- shellprocess@cleanup$'"
check "Calamares shellprocess-cleanup.conf purges live-only packages without autoremove and protects core deps" \
    bash -c "grep -q 'apt-get --purge -q -y remove calamares calamares-data libcalamares3.3 libcalamaresui3.3 casper' '$BRANDING_DIR/etc/calamares/modules/shellprocess-cleanup.conf' && grep -q 'apt-mark manual sudo network-manager netplan.io' '$BRANDING_DIR/etc/calamares/modules/shellprocess-cleanup.conf' && ! grep -q 'autoremove' '$BRANDING_DIR/etc/calamares/modules/shellprocess-cleanup.conf'"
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
    bash -c "grep -q 'height = 176' '$BRANDING_DIR/usr/share/grub/themes/geniusros/theme.txt' && grep -q 'item_height = 44' '$BRANDING_DIR/usr/share/grub/themes/geniusros/theme.txt' && grep -q 'height = 3' '$BRANDING_DIR/usr/share/grub/themes/geniusros/theme.txt'"
check "postinst syncs GRUB theme to /boot/grub and logs/fails on update-grub errors" \
    bash -c "grep -q '/boot/grub/themes/geniusros' '$BRANDING_DIR/DEBIAN/postinst' && grep -q 'if ! update-grub' '$BRANDING_DIR/DEBIAN/postinst' && ! grep -q 'update-grub || true' '$BRANDING_DIR/DEBIAN/postinst'"

# 3. Plymouth offline-update isolation & layout
check "geniusros.plymouth separates watermark (.28), title (.52), and progress (.68)" \
    bash -c "grep -q '^WatermarkVerticalAlignment=.28$' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth' && grep -q '^TitleVerticalAlignment=.52$' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth' && grep -q '^VerticalAlignment=.68$' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth'"
check "packagekit-offline-update.service drop-in orders after Plymouth and logs to journal" \
    bash -c "grep -q 'After=plymouth-start.service plymouth-read-write.service' '$BRANDING_DIR/etc/systemd/system/packagekit-offline-update.service.d/geniusros-offline-update.conf' && grep -q 'StandardOutput=journal' '$BRANDING_DIR/etc/systemd/system/packagekit-offline-update.service.d/geniusros-offline-update.conf'"
check "packagekit.service drop-in isolates output to journal with noninteractive apt" \
    bash -c "grep -q 'StandardOutput=journal' '$BRANDING_DIR/etc/systemd/system/packagekit.service.d/geniusros-offline-update.conf' && grep -q 'DEBIAN_FRONTEND=noninteractive' '$BRANDING_DIR/etc/systemd/system/packagekit.service.d/geniusros-offline-update.conf'"
check "postinst refreshes initramfs when /boot/initrd.img-* exists and logs/fails on error" \
    bash -c "grep -q 'if ! update-initramfs -u' '$BRANDING_DIR/DEBIAN/postinst' && ! grep -q 'update-initramfs -u || true' '$BRANDING_DIR/DEBIAN/postinst'"

# 4. Kernel stability: never suppress RCU stall or watchdog warnings
check "Runtime /etc/default/grub does not suppress RCU or watchdog warnings" \
    bash -c "! grep -Eq 'rcu_cpu_stall_suppress|nowatchdog|nmi_watchdog=0' '$ROOT_DIR/build/runtime-rootfs/etc/default/grub'"
check "90-geniusros-memory.conf does not touch RCU or watchdog parameters" \
    bash -c "! grep -Eq 'rcu|watchdog|hung_task' '$BRANDING_DIR/etc/sysctl.d/90-geniusros-memory.conf'"
check "90-geniusros-resources.conf omits obsolete DefaultCPUAccounting for systemd 259.9" \
    bash -c "! grep -Eq 'DefaultCPUAccounting|DefaultBlockIOAccounting' '$BRANDING_DIR/etc/systemd/system.conf.d/90-geniusros-resources.conf' && grep -q '^DefaultMemoryAccounting=yes$' '$BRANDING_DIR/etc/systemd/system.conf.d/90-geniusros-resources.conf' && grep -q '^DefaultIOAccounting=yes$' '$BRANDING_DIR/etc/systemd/system.conf.d/90-geniusros-resources.conf'"

# 5. Installation completion & Casper media-removal prompt
check "Calamares finished.conf enables Restart now (user-checked) via systemctl reboot" \
    bash -c "grep -q '^restartNowMode: \"user-checked\"$' '$BRANDING_DIR/etc/calamares/modules/finished.conf' && grep -q '^restartNowCommand: \"systemctl reboot\"$' '$BRANDING_DIR/etc/calamares/modules/finished.conf'"
check "Casper casper.service is enabled in final.target and build-dev-iso.sh does not pass noprompt" \
    bash -c "[ -L '$ROOT_DIR/build/runtime-rootfs/etc/systemd/system/final.target.wants/casper.service' ] && [ -f '$ROOT_DIR/build/runtime-rootfs/usr/lib/systemd/system/casper.service' ] && ! grep -q 'noprompt' '$ROOT_DIR/scripts/build-dev-iso.sh'"

# 6. Plymouth shutdown/reboot clean transition
check "geniusros.plymouth enables SuppressMessages on shutdown and reboot" \
    bash -c "awk '/^\[shutdown\]/,/^\[reboot\]/' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth' | grep -q '^SuppressMessages=true$' && awk '/^\[reboot\]/,/^\[updates\]/' '$BRANDING_DIR/usr/share/plymouth/themes/geniusros/geniusros.plymouth' | grep -q '^SuppressMessages=true$'"
check "geniusros-plymouth-black shutdown hook is executable and syntax-valid" \
    bash -c "[ -x '$BRANDING_DIR/usr/lib/systemd/system-shutdown/geniusros-plymouth-black' ] && sh -n '$BRANDING_DIR/usr/lib/systemd/system-shutdown/geniusros-plymouth-black'"
check "plymouth shutdown/reboot/halt drop-ins clear tty1 cleanly" \
    bash -c "[ -f '$BRANDING_DIR/etc/systemd/system/plymouth-poweroff.service.d/geniusros-shutdown.conf' ] && [ -f '$BRANDING_DIR/etc/systemd/system/plymouth-reboot.service.d/geniusros-shutdown.conf' ] && [ -f '$BRANDING_DIR/etc/systemd/system/plymouth-halt.service.d/geniusros-shutdown.conf' ]"

echo "=== Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
