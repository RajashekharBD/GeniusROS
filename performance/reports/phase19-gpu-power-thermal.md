# Phase 19 — GPU, Power, Battery and Thermal Management

Status: implemented and packaged. **No physical-hardware claims** —
GPU switching, fan behavior and battery thresholds are validated only
to the extent stated under Testing.

## Architecture

### GPU management (Hardware & Drivers subpage + Quick Settings)

- Capability detection first: `switcheroo-control` D-Bus
  (`net.hadess.SwitcherooControl`, `NumGPUs`/`GPUs`) async. PRIME
  controls are built **only** when ≥2 GPUs with a discrete one are
  reported; otherwise the section is absent (MDK/VBox single-GPU:
  hidden, verified "0 GPU(s), no PRIME controls" in MDK log).
- Mode from `prime-select query` (intel/on-demand/nvidia); switching
  via `pkexec prime-select <mode>` async subprocess from both GCC and
  the QS toggle. Restart-required banner shown on success (login1
  reboot action in GCC; QS relies on the same banner-class notice via
  its status text — logout/reboot requirement is stated in the GCC
  row sublabel and QS subtitle).
- Per-application offload: when Hybrid (on-demand) is active, apps use
  switcheroo's environment (`__NV_PRIME_RENDER_OFFLOAD` etc.) through
  the platform's normal mechanisms; no custom launcher plumbing.
  AMD/Intel-only systems keep Mesa built-ins; nothing is offered.
- Graphics info rows show each GPU name from switcheroo (Discrete/
  Default tags parsed). Utilization/VRAM/temp/power have no generic
  D-Bus source (nvidia-smi is vendor-specific and not installed by
  default); not fabricated — see Remaining validation.

### Power modes

Unchanged upstream path, verified present: `power-profiles-daemon`
1.0 / PPD 0.30 + GCC Power panel + QS Power Mode selector
(`powerProfiles.js`), all `org.freedesktop.UPower.PowerProfiles`.
Platforms without `platform_profile` support simply don't offer
Performance (PPD capability-gated upstream). No competing daemon.

### Battery

- Hardware page now shows a read-only Battery group when UPower
  reports a battery: Charge % + state, Health (`Capacity`), design
  capacity and full-charge capacity (`EnergyFullDesign`/`EnergyFull`),
  updated via `PropertiesChanged` only while the page exists — no
  polling, nothing runs while Settings is closed.
- Charging thresholds: upstream Power panel already provides
  "Preserve Battery Health" via UPower `EnableChargeThreshold`
  (capability-gated, password fallback n/a). The Hardware page shows
  its state (when UPower reports support) and points there — no
  duplicate control, no direct sysfs/EC writes from GeniusROS code.

### Fan / thermal

Read-only detection in the Hardware page: hwmon temperature and fan
RPM rows are built only from sensors the kernel actually exposes
(`/sys/class/hwmon/*/temp*_input`, `fan*_input`). **No manual fan
controls**: there is no generic safe interface across vendors (writes
go to vendor ECs), and the instructions forbid arbitrary EC writes.
"A maximum-performance fan mode" is therefore not exposed anywhere
Phase 19 ships; if a future platform exposes a firmware-supported
profile interface (e.g. `platform_profile` fan modes), it can be
added behind the same capability gate. Firmware thermal protection
is untouched.

### Quick Settings GPU toggle

New `js/ui/status/gpuMode.js` (mirrors `powerProfiles.js`):
- Hidden by default; shown only after switcheroo reports ≥2 GPUs and
  `prime-select query` returns a known mode (one-shot async probes at
  shell startup — no polling).
- Click cycles Integrated → Hybrid → Dedicated via
  `pkexec prime-select`; success writes the shared
  `org.gnome.shell geniusros-gpu-mode` GSettings key.
- GCC writes the same key after a successful switch; QS toggle
  follows `changed::` — the two surfaces stay in sync without either
  polling. `prime-select` remains the source of truth (key is a
  mirror; QS re-probes it at startup).
- Panel-bar icon appears only in Dedicated mode (same binding pattern
  as Power Profiles). Wi-Fi/Bluetooth/battery QS items are upstream
  and untouched; battery % comes from the existing UPower backend.

### Phase 18 safety follow-up (driver switching)

Remove-then-install replaced by: (1) unprivileged
`apt-get install -s` simulation must succeed before anything is
touched; (2) a driver switch is then **one coordinated**
`pkexec apt-get install -y <new>` transaction (apt removes the
conflicting driver itself); fresh installs still use
`pkexec ubuntu-drivers install`. Failures leave the working driver
in place and report the tool's error tail; auth cancellation is
distinguished (exit 126).

### MDK ubuntu-drivers fix

Root cause: MDK runs the dev GCC on the WSL host, which lacks
`ubuntu-drivers`. Harness now prepends runtime-rootfs `usr/bin` to
`PATH` and its `dist-packages` to `PYTHONPATH`, so MDK exercises the
real shipped binary (host `apt_pkg` is compatible). GCC error states
are now distinct: missing tool → "Driver detection unavailable"
(install ubuntu-drivers-common guidance); launch failure →
"Could not detect hardware" (details in debug log via `g_debug`);
tool ran, no devices → "No additional drivers required". No results
are fabricated in any state.

## Dependencies (manifest + runtime)

`nvidia-prime` (prime-select; moved OPTIONAL→RECOMMENDED in
`graphics_and_drivers`, installed), `switcheroo-control` (already
RECOMMENDED/installed), plus Phase 18 additions retained
(`fwupd`, `snapd`, `alsa-utils`, `packagekit`, `gnome-software`).
No new daemons; switcheroo-control and power-profiles-daemon are
D-Bus-activated on demand.

## Security

- All privileged operations are narrow `pkexec` invocations of named
  system tools with fixed argument shapes (driver package names come
  from `ubuntu-drivers` output for the detected device, GPU mode is
  one of three fixed strings); Settings never runs as root.
- Battery threshold writes stay inside UPower's own Polkit-gated
  method (upstream); GeniusROS adds no sysfs/EC writes anywhere.
- QS toggle spawns only `prime-select query` and
  `pkexec prime-select <fixed-mode>`; failures are logged, state key
  only written on verified success.

## Testing

- **MDK (simulated):** hardware page opens via panel parameter;
  detection runs async with the real runtime `ubuntu-drivers`
  (PATH+PYTHONPATH harness fix) without blocking panel switching;
  switcheroo chain completes ("0 GPU(s), no PRIME controls" — GPU
  section correctly hidden on this single-virtual-GPU host); QS
  gpuMode module loads with zero JS errors (toggle hidden, no
  device); no segfaults; all shell/GCC patches fuzz=0 in sequence.
  `ubuntu-drivers devices` itself takes ~3.3s on this host, so
  full detection completion is best observed in a longer-lived
  interactive session or on target hardware.
- **Packaging:** GCC +geniusros17 and GNOME Shell +geniusros10 built
  and validated; runtime audit PASS=45 FAIL=0; ISO validated
  (El Torito, contents spot-checked: gpuMode.js in GResource
  manifest via shell package, prime-select present).
  Caught during packaging: `gpuMode.js` must be listed in
  `js-resources.gresource.xml` or it never installs — fixed and
  rebuilt as shell rev10 (rev9 without the entry was discarded).
- **VirtualBox / physical:** not yet exercised for Phase 19.

## Final ISO

`build/iso/GeniusROS-runtime-test-amd64.iso`, 1.9 GiB, ZSTD, sha256
`dea86ac3d3fc5eaf8eaa3feec2dcfe4f9bde2c0a52778f1f50b141b9f350141b`,
dev-user owned, El Torito BIOS+UEFI OK. GCC +geniusros17 and GNOME
Shell +geniusros10 installed and verified in the squashfs (gpuMode.js
present in libshell GResource). Previous ISOs preserved
(`-bootv4`, `-infinity`, `-bootv3`, …).

## Remaining hardware validation (required before claiming support)

1. Hybrid laptop (e.g. RTX 3050 + Intel/AMD iGPU): PRIME controls
   appear in GCC and QS, mode switch applies after reboot, per-app
   offload works, Secure Boot/MOK flow intact.
2. Battery laptop with charge-threshold support (e.g. IdeaPad
   conservation / ASUS limit): Hardware page battery values match
   `upower -d`; Power-panel preservation toggle works; values update
   live without polling.
3. Thermal: laptop with exposed hwmon sensors shows plausible temps;
   no fan control is offered (by design — revisit only if a
   firmware-supported fan-mode interface is identified).
4. Single-GPU desktop/VM: no GPU section/toggle anywhere (hidden),
   "No additional drivers required" path correct.
