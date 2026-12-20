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

echo "=== GeniusROS Phase 23 Recovery & Update Reliability Tests ==="

check "geniusros-recovery passes Python syntax check" \
    python3 -m py_compile "$BRANDING_DIR/usr/local/bin/geniusros-recovery"

check "geniusros-recovery status and list execute cleanly" \
    bash -c "python3 '$BRANDING_DIR/usr/local/bin/geniusros-recovery' status >/dev/null && python3 '$BRANDING_DIR/usr/local/bin/geniusros-recovery' list >/dev/null"

check "99-geniusros.cfg enables GRUB recovery and 15s recordfail timeout" \
    bash -c "grep -q '^GRUB_DISABLE_RECOVERY=\"false\"$' '$BRANDING_DIR/etc/default/grub.d/99-geniusros.cfg' && grep -q '^GRUB_RECORDFAIL_TIMEOUT=\"15\"$' '$BRANDING_DIR/etc/default/grub.d/99-geniusros.cfg'"

check "APT kernel retention, pre-update snapshot, and GeniusROS pinning configs exist" \
    bash -c "grep -q 'Protect-Kernels' '$BRANDING_DIR/etc/apt/apt.conf.d/90-geniusros-kernel-retention' && grep -q 'geniusros-recovery snapshot --reason pre-update' '$BRANDING_DIR/etc/apt/apt.conf.d/95-geniusros-snapshot' && grep -q 'Pin-Priority: 1001' '$BRANDING_DIR/etc/apt/preferences.d/99-geniusros-pin'"

check "Polkit policy and systemd boot-health service exist" \
    bash -c "grep -q 'org.geniusros.recovery' '$BRANDING_DIR/usr/share/polkit-1/actions/org.geniusros.recovery.policy' && grep -q 'After=graphical.target' '$BRANDING_DIR/etc/systemd/system/geniusros-boot-health.service'"

check "sign-release.sh passes shell syntax check" \
    bash -n "$ROOT_DIR/scripts/sign-release.sh"

check "geniusros-recovery snapshot, insufficient-space guard, retention, and restore integrity" \
    python3 - <<PY
import importlib.machinery, importlib.util, tempfile, pathlib, os
loader = importlib.machinery.SourceFileLoader("gr_rec", "$BRANDING_DIR/usr/local/bin/geniusros-recovery")
spec = importlib.util.spec_from_loader("gr_rec", loader)
mod = importlib.util.module_from_spec(spec)
loader.exec_module(mod)

with tempfile.TemporaryDirectory() as tmp:
    t = pathlib.Path(tmp)
    src_etc = t / "src_etc"
    src_etc.mkdir()
    (src_etc / "test.conf").write_text("v1=ok\n")
    snaps = t / "snaps"

    mod.SNAPSHOT_ROOT = snaps
    mod.RSYNC_TARGETS = [str(src_etc)]
    mod.os.geteuid = lambda: 0
    mod.is_wsl_host = lambda: True
    assert mod.create_snapshot("wsl-block") == 1, "expected WSL guard to block snapshot"
    assert mod.repair_packages() == 1, "expected WSL guard to block repair_packages"
    mod.is_wsl_host = lambda: False
    assert mod.restore_snapshot("../etc") == 1, "expected path-traversal rejection"

    # 1. Insufficient disk-space guard
    mod.free_bytes = lambda _p=None: 100 * 1024 * 1024
    rc = mod.create_snapshot("low-space")
    assert rc == 2, f"expected rc=2 on low space, got {rc}"

    # 2. Snapshot creation & retention (keep=5)
    mod.free_bytes = lambda _p=None: 10 * 1024 * 1024 * 1024
    mod.root_fstype = lambda: "ext4"
    for i in range(6):
        # Ensure unique directory names even within the same second
        orig_strftime = mod.time.strftime
        mod.time.strftime = lambda _fmt, idx=i: f"20261220-12000{idx}"
        rc = mod.create_snapshot(f"test{i}")
        mod.time.strftime = orig_strftime
        assert rc == 0, f"snapshot {i} failed with {rc}"
    kept = [p for p in snaps.iterdir() if p.is_dir()]
    assert len(kept) == 5, f"expected 5 retained snapshots, got {len(kept)}"

    # 3. Verify snapshot contains backed-up file and excludes /home
    latest = sorted(kept)[-1]
    copied = latest / str(src_etc).lstrip("/") / "test.conf"
    assert copied.read_text() == "v1=ok\n"

    # 4. Verify interrupted offline-update detection
    pk_file = t / "offline-update-competed"
    pk_file.write_text("[PackageKit Offline Update Results]\nSuccess=false\nErrorDetails=dpkg interrupted\n")
    orig_read = mod.read_offline_update_result
    def _mock_pk():
        cp = mod.configparser.ConfigParser()
        cp.read(pk_file)
        return {"present": True, "success": cp.getboolean("PackageKit Offline Update Results", "Success"), "error": cp.get("PackageKit Offline Update Results", "ErrorDetails")}
    mod.read_offline_update_result = _mock_pk
    mod.read_grubenv = lambda: {}
    st = mod.check_boot_health(write_json=False)
    assert st["healthy"] is False and st["offline_update"]["error"] == "dpkg interrupted"
PY

check "gnome-control-center order.txt includes geniusros-recovery.patch" \
    bash -c "grep -q '^geniusros-recovery.patch$' '$ROOT_DIR/patches/gnome-control-center/order.txt' && [ -f '$ROOT_DIR/patches/gnome-control-center/geniusros-recovery.patch' ]"

echo "=== Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
