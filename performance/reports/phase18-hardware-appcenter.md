# Phase 18 — Hardware/Driver Management, Fingerprint, App Center

Status: implemented and packaged; MDK-validated where possible.
**No physical-hardware claims** — NVIDIA/fingerprint behavior on real
hardware remains to be validated (see last section).

## Architecture

### Hardware & Drivers (new subpage in existing Ubuntu panel)

`patches/gnome-control-center/geniusros-hardware-drivers.patch` adds a
"Hardware and Drivers" hub row + subpage to `cc-ubuntu-panel`
(single-component rule preserved; no new panel). Flow, all async and
non-blocking (verified in MDK: panel switching stays ~200–500 ms while
detection runs):

1. On subpage first map: `ubuntu-drivers devices` via
   `GSubprocess` (unprivileged), parsed per the tool's own format
   (`== modalias ==`, `vendor/model`, `driver : pkg - distro …`).
2. Installed check: one `dpkg-query -W` async call for all listed
   drivers.
3. UI built natively: per-device `AdwPreferencesGroup` (vendor+model),
   "Current driver" row, one row per available driver with
   flavor subtitle (Recommended / Free / Non-free / Built-in) and an
   Install/Remove button (suggested-action for the recommended driver).
   Empty/error states use `AdwStatusPage` (no drivers required /
   detection failed with the tool's own error tail).
4. Install: `pkexec ubuntu-drivers install <pkg>`; driver switch first
   removes the currently installed driver (`pkexec apt-get remove`);
   remove: `pkexec apt-get remove -y <pkg>`. Polkit auth via the shell
   agent; Settings never runs as root. Progress is indeterminate
   (pulse) with a status line; failures surface the tool's error tail;
   exit 126 → "Authentication cancelled".
5. Success → `AdwBanner` "Restart required" with Restart Now
   (login1 `Reboot(true)` async, polkit-interactive).

Never-auto-install: packages are only ever installed from an explicit
button click for a driver `ubuntu-drivers` itself listed for that
device. Secure Boot/MOK: `ubuntu-drivers` handles DKMS signing prompts
natively (its output warns about MOK enrollment when the kernel
requires DKMS); nothing in GeniusROS bypasses it.

MDK note: `ubuntu-drivers` is absent on the WSL host, so MDK shows the
graceful error page (no crash, no criticals, detection verified
non-blocking). In the chroot with `alsa-utils` present (now in the
manifest), `ubuntu-drivers devices` completes and returns no devices
on virtual hardware → "No additional drivers required" path.

### Fingerprint (upstream, verified — no new GCC code)

GNOME Control Center 50 already ships complete fingerprint support in
the Users panel (`CcFingerprintManager`/`CcFingerprintDialog` over the
fprintd D-Bus API, row auto-hidden when no device/state). Runtime
already contained `fprintd` + `libfprint-2-2` + `libpam-fprintd`.
Missing piece was login integration: branding postinst now runs
`pam-auth-update --enable fprintd --force` when the profile/module are
present (verified non-interactive in chroot: `pam_fprintd.so
[success=2 default=ignore]` inserted before `pam_unix`, password
fallback intact). Enrollment/verify/delete stay in fprintd's own
storage (no custom biometric storage, no auth bypass). In MDK there is
no reader, so the Users fingerprint row correctly stays hidden.

### App Center (GNOME Software, branded; snap-store evaluated and rejected)

Audit: `snap-store` has **no deb candidate** in Ubuntu 26.04 archives
(the Flutter App Center is snap-only) and was absent from the runtime;
`gnome-software 50.0-1` (deb, GTK4) is available. Decision: ship GNOME
Software as the App Center — deb support via PackageKit, snap support
via its snap plugin against the included `snapd`, firmware updates via
`fwupd`. Branding without duplicating the store:
`/etc/xdg/applications/org.gnome.Software.desktop` mask entry
(Name "GeniusROS App Center", Infinity `geniusros-appcenter` icon,
upstream `Exec=gnome-software %U`) — XDG precedence replaces the stock
entry, exactly one launcher item. Flatpak: not included (plugin needs
the `flatpak` package + a remote definition); evaluated and deferred
per instructions — no new dependency now, no broken Flatpak promises
in UI (GNOME Software hides the flatpak plugin when flatpak is absent).

Installed into runtime rootfs (incremental, audit PASS=45 FAIL=0):
`gnome-software 50.0-1`, `packagekit 1.3.4`, `fwupd 2.1.6`,
`snapd 2.78`, `alsa-utils` (fixes `ubuntu-drivers devices` audio
probe). Manifest `minimal-packages.json` updated to match
(gnome-software/packagekit REQUIRED, snapd RECOMMENDED, fwupd moved to
graphics RECOMMENDED, fprintd/libpam-fprintd RECOMMENDED,
alsa-utils RECOMMENDED under networking/audio).

## Final ISO

`build/iso/GeniusROS-runtime-test-amd64.iso`, 1.9 GiB (grew with
gnome-software/snapd/fwupd), ZSTD, sha256
`5130e4d0f8a9d9058ce75e15285a705658e6d38d6ebdab14d4e11b8e1babc050`,
owned by the dev user, El Torito BIOS+UEFI OK. Squashfs verified to
contain the App Center mask entry, `gnome-software` binary and
Infinity app-center icons; GCC is `+geniusros16`. Previous ISOs
preserved (`-bootv4`, `-infinity`, `-bootv3`, …). One build retry was
needed for a transient Ubuntu mirror sync error in the build chroot
(`Packages.xz` size mismatch) — resolved by pointing the chroot's
security pocket at archive.ubuntu.com; no code impact.

## Modified files

- `patches/gnome-control-center/geniusros-hardware-drivers.patch` (new;
  `cc-ubuntu-panel.{blp,c}`), GCC production package rev16
- `packages/geniusros-branding/`: appcenter icon variants (generator),
  `/etc/xdg/applications/org.gnome.Software.desktop` mask, postinst PAM
  enablement, version 0.1.12-dev; `scripts/build-dev-iso.sh` loadfont 22px
- `manifests/minimal-packages.json`, `manifests/resolved-packages.txt`
- Casper set committed separately (`e9ec406`) and preserved

## Testing

- Patch: all 9 GCC patches apply `--fuzz=0` in sequence; dev-build clean.
- MDK (WSL nested, simulated): hardware subpage opens via panel
  parameter, detection starts async, panel switching unaffected,
  graceful error page (tool absent on host), zero hardware-widget
  criticals, no segfaults. Repeated-activation regressions from
  Phase 17.1 remain fixed (mask-media deferral in this build).
- Rootfs: audit PASS=45 FAIL=0; PAM fingerprint line verified in
  `/etc/pam.d/common-auth` with password fallback; store desktop mask
  + Infinity icons verified in rootfs and ISO squashfs.
- VirtualBox: **not yet booted for Phase 18** — see below.

## Security considerations

- Driver installs require Polkit auth (pkexec / PackageKit daemon);
  Settings is never escalated wholesale. Only drivers listed by
  `ubuntu-drivers` for the detected device are offered.
- Fingerprint templates live only in fprintd's storage; PAM profile is
  Ubuntu's own (`success=end default=ignore` → password fallback).
- App Center purchases/installs go through PackageKit/snapd Polkit
  actions (shell agent), same as stock Ubuntu.
- Secure Boot: DKMS/MOK flow is ubuntu-drivers' own; nothing here
  disables or bypasses signature checks.

## Remaining hardware validation (required before claiming support)

1. **Physical NVIDIA system (e.g. RTX 3050):** Settings → Hardware and
   Drivers lists the GPU, recommended proprietary/open driver installs
   via pkexec, reboot banner appears, DKMS+MOK enrollment works under
   Secure Boot, `nvidia-smi` sane after reboot. Also test driver
   switch (proprietary ↔ nouveau builtin) and removal.
2. **Fingerprint reader hardware:** Users panel shows the fingerprint
   row, enroll/verify/delete work, login/unlock by finger works,
   wrong-finger falls back to password.
3. **VirtualBox boot of this ISO:** App Center appears in the launcher
   as "GeniusROS App Center" with Infinity icon, Deb search/install
   works, Snap tab behaves with snapd running in live session;
   Hardware page shows the virtual GPU gracefully (no proprietary
   drivers offered for VMSVGA).
4. AMD/Intel iGPU: confirm built-in Mesa path shows "No additional
   drivers required" and no spurious install offers.
