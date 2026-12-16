# Control Center startup A/B — MDK, 2026-12-16

Environment: MDK — WSL2 nested Wayland (`gnome-shell --devkit --wayland
--mode=ubuntu`), isolated HOME/session per run, host system bus shared
with the MDK session (`org.freedesktop.ModemManager1.service` present on
host; `ModemManager.service` has `ConditionVirtualization=!container`,
skipped under WSL after a variable systemd/dbus activation latency).
Binaries: GeniusROS `build/dev-gcc/bin/gnome-control-center` (HEAD
`8444be5` + `geniusros-async-wwan-init.patch`) vs stock
`/usr/bin/gnome-control-center` (Ubuntu 50.3-0ubuntu0.3), same harness
(`scripts/test-desktop-panel.sh --measure-performance` via
`performance/benchmarks/control-center-startup.sh`), monotonic timing.

**Readiness definition:** `wait_cc_ready` polls RSS stability, then
probes with a no-arg remote GApplication activation (`timeout 5
gnome-control-center`). Ready = the primary's main loop dispatched and
answered it. D-Bus `Peer.Ping` is *not* used: it is answered by the
connection thread while the main thread is blocked (verified: stock
"ready" in 378 ms to Ping while its main thread was inside the 25 s
WWAN sync block). Probe granularity adds up to one 5 s timeout quantum
in the worst case; warm medians below are tight (n=3 spread ≤1.6 s).

## Results

### GeniusROS (async WWAN)

| Metric | Value |
|---|---|
| cold startup | 4395 ms |
| warm startup | 1122 ms |
| warm cycles (n=3) | 1094 / 1099 / 1105 ms, **median 1099 ms** |
| panel_activation_ubuntu | 114 ms |
| panel_activation_multitasking | 241 ms |
| panel_activation_mouse | 472 ms |
| cold RSS | 416948 kB |

### Stock Ubuntu (upstream sync WWAN)

| Metric | Value |
|---|---|
| cold startup | 7690 ms |
| warm startup | 27099 ms |
| warm cycles (n=3) | 28585 / 27054 / 28390 ms, **median 28390 ms** |
| panel_activation_ubuntu | 108 ms |
| panel_activation_multitasking | 184 ms |
| panel_activation_mouse | 438 ms |
| cold RSS | 391292 kB |

## Interpretation

- **Fresh-process responsiveness: GeniusROS median 1099 ms vs stock
  28390 ms warm in MDK — ~26× faster.** Stock's warm cycles are the
  upstream `mm_manager_new_sync()` 25 s service-start timeout
  (`cc-wwan-panel.c`, called from `cc_panel_loader_fill_model()` during
  startup, before window creation) plus construction/probe time. The
  2026-12-15 baseline (`control-center-baseline-2026-12-15.md`) shows
  the same block from the other side: 25.000 s timeouts, panel
  activations starved past the 8 s harness cap, and false-fast
  443–869 ms "ready" readings from the old RSS proxy.
- Stock cold (7690 ms) < stock warm here: host system-bus activation
  latency is variable (fast condition-unmet failure vs full 25 s
  `service_start_timeout`); the sync call is on the startup path either
  way, so its cost is whatever the host bus decides, every launch.
- Panel switching after start is comparable (108–472 ms both), so the
  GeniusROS panels are not the bottleneck; the 25 s startup block was.
- GeniusROS cold (4395 ms) includes first-run page-cache/icon-theme
  costs in the fresh isolated MDK HOME. Warm 1.1 s in MDK (nested
  software-rendered compositor) is still above the 500 ms warm target;
  production-ISO/VBox measurement is needed before calling it a miss —
  see limitations.

## Remaining limitations / next profiling

- Fresh-launch cost (~1.1 s warm MDK) is process spawn + GTK init +
  panel-list construction + ubuntu panel template + first frame in the
  nested compositor. No per-phase breakdown yet; if ISO/VBox numbers
  also miss target, profile template construction (Sysprof) before
  considering lazy subpage construction.
- RSS here is VmRSS (shared pages counted per process); PSS not yet
  measured. GeniusROS cold RSS is higher (larger ubuntu panel/widgets).
- Frame timing, GPU, idle CPU, and leak-across-cycles not measured in
  this run; the harness reports shell/CC RSS per cycle (stable ~330 MB
  shell across cycles in both runs, no growth observed).
- WWAN race: a WWAN panel opened before the async ModemManager lookup
  completes shows no devices (panel init already tolerates a missing
  manager); reopening is correct. See the patch comment.
