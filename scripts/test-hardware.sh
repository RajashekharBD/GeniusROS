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

echo "=== GeniusROS Phase 23H Hardware Management Tests ==="

check "geniusros-hardware passes Python syntax check" \
    python3 -m py_compile "$BRANDING_DIR/usr/local/bin/geniusros-hardware"

check "geniusros-hardware status executes cleanly" \
    python3 "$BRANDING_DIR/usr/local/bin/geniusros-hardware" status >/dev/null

check "Polkit policy org.geniusros.hardware exists" \
    grep -q 'org.geniusros.hardware' "$BRANDING_DIR/usr/share/polkit-1/actions/org.geniusros.hardware.policy"

check "geniusros-hardware parses hwmon, asus-nb-wmi, kbd_backlight, and rejects unsupported modes" \
    python3 - <<PY
import importlib.machinery, importlib.util, tempfile, pathlib
loader = importlib.machinery.SourceFileLoader("gr_hw", "$BRANDING_DIR/usr/local/bin/geniusros-hardware")
spec = importlib.util.spec_from_loader("gr_hw", loader)
mod = importlib.util.module_from_spec(spec)
loader.exec_module(mod)

with tempfile.TemporaryDirectory() as tmp:
    sysfs = pathlib.Path(tmp)
    hw = sysfs / "class" / "hwmon" / "hwmon0"
    hw.mkdir(parents=True)
    (hw / "name").write_text("asus\n")
    (hw / "temp1_input").write_text("54000\n")
    (hw / "temp1_label").write_text("CPU\n")
    (hw / "fan1_input").write_text("2400\n")

    asus = sysfs / "devices" / "platform" / "asus-nb-wmi"
    asus.mkdir(parents=True)
    (asus / "throttle_thermal_policy").write_text("0\n")
    (asus / "fan_boost_mode").write_text("0\n")

    kbd = sysfs / "class" / "leds" / "asus::kbd_backlight"
    kbd.mkdir(parents=True)
    (kbd / "brightness").write_text("2\n")
    (kbd / "max_brightness").write_text("3\n")

    mod.SYSFS_ROOT = sysfs
    mod.os.geteuid = lambda: 0

    hm = mod.read_hwmon()
    assert hm["temps"][0]["celsius"] == 54.0
    assert hm["fans"][0]["rpm"] == 2400

    prof = mod.detect_profiles()
    assert prof["backend"] == "asus-nb-wmi"
    assert prof["supported"] == ["whisper", "standard", "performance", "full-speed"]
    assert mod.set_profile("full-speed") == 0
    assert (asus / "fan_boost_mode").read_text().strip() == "1"

    kb = mod.detect_kbd_backlight()
    assert kb["supported"] is True and kb["brightness"] == 2 and kb["max_brightness"] == 3

    # Unsupported hardware check (VM without sysfs or powerprofilesctl)
    mod.SYSFS_ROOT = sysfs / "empty"
    mod.shutil.which = lambda _cmd: None
    assert mod.set_profile("full-speed") == 2
PY

echo "=== Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
