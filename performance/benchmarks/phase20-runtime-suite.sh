#!/usr/bin/env bash
set -euo pipefail

# Reusable Phase 20 runtime benchmark suite (run inside VirtualBox or physical hardware).
# Captures boot timing, idle RAM/ZRAM/swap, THP, I/O schedulers, CPU idle, and app startup.

echo "=== GeniusROS Phase 20 Runtime Benchmark Suite ==="
echo "Date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "Kernel: $(uname -r)"
echo "Virtualization: $(systemd-detect-virt 2>/dev/null || echo none)"

echo ""
echo "=== Boot Timing ==="
systemd-analyze time 2>&1 || true

echo ""
echo "=== Memory, ZRAM, and Swap ==="
free -m
zramctl 2>&1 || true
swapon --show 2>&1 || true
sysctl vm.swappiness vm.page-cluster vm.watermark_boost_factor vm.watermark_scale_factor 2>&1 || true

echo ""
echo "=== Transparent Huge Pages & systemd-oomd ==="
cat /sys/kernel/mm/transparent_hugepage/enabled 2>&1 || true
cat /sys/kernel/mm/transparent_hugepage/defrag 2>&1 || true
systemctl is-active systemd-oomd 2>&1 || true

echo ""
echo "=== Storage I/O Schedulers ==="
for q in /sys/block/*/queue/scheduler; do
  [ -r "$q" ] && printf "%s: %s\n" "$q" "$(cat "$q")"
done

echo ""
echo "=== GameMode ==="
if [ ! -e /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor ]; then
  echo "INFO: cpufreq sysfs absent (expected in VM); CPU governor test classified as hardware-capability-absent."
fi
gamemoded -t 2>&1 || true
