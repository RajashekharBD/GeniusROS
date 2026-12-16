# Control Center startup benchmark (MDK)

- Date (UTC): 2026-12-16 05:47
- Environment: MDK (WSL2 nested Wayland, host system bus shared)
- Host: Linux 6.18.58.1-microsoft-standard-WSL2 x86_64 GNU/Linux | 12th Gen Intel(R) Core(TM) i7-12700H
- Renderer note: nested compositor software/Vulkan fallback; MDK numbers are not hardware truth.
- Readiness: remote activation dispatched by primary main loop (not RSS-stable or Peer.Ping proxy).
- GeniusROS HEAD: 751f086 perf(phase17): async WWAN init, permanent performance standard, MDK A/B benchmark

### GeniusROS (dev-gcc)
- control_center_cold_startup_ms: 2445
- control_center_warm_startup_ms: 1300
- warm_cycle_startup_ms: n=3 median=1084 min=933 max=1100 all=[1100, 1084, 933]
- panel_activation_ubuntu_ms: median=112 all=[112]
- panel_activation_multitasking_ms: median=230 all=[230]
- panel_activation_mouse_ms: median=451 all=[451]
- control_center_cold_rss_kb: 237080
- panel_activation_timeout_capped: no
