# Control Center startup baseline — MDK, 2026-12-15 (BEFORE async-WWAN fix)

Environment: MDK — WSL2 nested Wayland (`gnome-shell --devkit --wayland
--mode=ubuntu`), dev-gcc GeniusROS Control Center
(`build/dev-gcc/bin/gnome-control-center`), host system bus shared with
the MDK session. Monotonic timings from
`scripts/test-desktop-panel.sh --measure-performance`
(`build/logs/test-desktop-panel.log`, GeniusROS HEAD `8444be5`).
**These numbers used the old RSS-stable readiness proxy and are
false-fast; see root cause below.**

## Measured

| Metric | Value |
|---|---|
| `control_center_cold_startup_ms` | 1133 |
| `control_center_warm_startup_ms` | 869 |
| `warm_cycle_1/2/3_startup_ms` | 467 / 456 / 443 |
| `panel_activation_ubuntu_ms` | 8030 (hit the 8 s harness timeout) |
| `panel_activation_multitasking_ms` | 8020 (hit the 8 s harness timeout) |
| `panel_activation_mouse_ms` | 6421 |
| `control_center_warm_rss_kb` | 66636 |
| `gnome_shell_rss_kb_at_ready` | ~327–332 MB |

Log evidence (same run): at 19:25:33.638 the running Control Center logged
`cc-wwan-panel: Error connecting to ModemManager: … timed out
(service_start_timeout=25000ms)`, ~25 s after the warm process launch at
~19:25:08.6. `DING` (desktop icons) restarted every ~3 s throughout,
unrelated noise.

## Root cause (confirmed)

Upstream `cc_wwan_panel_static_init_func()`
(`panels/wwan/cc-wwan-panel.c`) runs during
`cc_panel_loader_fill_model()` → `cc_application_startup()`, **before the
window is created**, and calls `g_bus_get_sync()` +
`mm_manager_new_sync()`. The latter performs a synchronous
`StartServiceByName("org.freedesktop.ModemManager1")` activation on the
system bus. In MDK that is the **host** WSL system bus
(`/usr/share/dbus-1/system-services/org.freedesktop.ModemManager1.service`
exists on the host), where activation does not complete and returns only
after the 25 s `service_start_timeout`. The main thread is blocked for
that long:

- the first Settings window appears ~25 s after launch (user-visible:
  Settings far slower than Files, which has no such sync call);
- GApplication `CommandLine` messages queued during the block starve —
  hence panel activations hitting the 8 s harness cap while the warm
  process had reported "ready" after 869 ms;
- repeated fresh-process launches reported 443–467 ms because the
  RSS-stable proxy fires during the blocked wait.

Ruled out by inspection: eager panel construction (panels are lazy,
`cc-panel-loader.c` / `cc-window.c` load-on-activate), native search init
(lazy on typing), GeniusROS patches (no `*_sync` D-Bus calls; ubuntu-panel
proxies are async; multitasking live-preview file I/O runs only when that
panel opens), traffic-light CSS (small file import at GTK startup).

Stock Ubuntu `gnome-control-center` (50.3) contains the same upstream
`cc_wwan` static-init code (`gresource.cc_wwan` present in
`/usr/bin/gnome-control-center`), so stock blocks identically in MDK —
this is an upstream defect exposed by the MDK host system bus, not a
GeniusROS regression. In the production rootfs there is no ModemManager
system service (`build/runtime-rootfs/usr/share/dbus-1/system-services/`
has no `org.freedesktop.ModemManager1.service`), so activation fails fast
there; the delay is MDK-specific in duration but the sync-on-startup
pattern is wrong everywhere.

## Fix

`patches/gnome-control-center/geniusros-async-wwan-init.patch`: WWAN
static-init now uses `g_bus_get()` + `mm_manager_new()` async APIs,
starts search-only, and resolves panel visibility when ModemManager
answers. The MDK harness readiness check now requires a remote
GApplication activation to be dispatched by the primary's main loop
(D-Bus `Peer.Ping` was tried first and rejected: the connection thread
answers it while the main thread is still blocked). After-fix A/B
numbers: see `control-center-startup-2026-12-16.md`.
