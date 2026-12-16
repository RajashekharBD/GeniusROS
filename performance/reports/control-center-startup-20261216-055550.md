# Control Center startup benchmark (MDK)

- Date (UTC): 2026-12-16 05:55
- Environment: MDK (WSL2 nested Wayland, host system bus shared)
- Host: Linux 6.18.58.1-microsoft-standard-WSL2 x86_64 GNU/Linux | 12th Gen Intel(R) Core(TM) i7-12700H
- Renderer note: nested compositor software/Vulkan fallback; MDK numbers are not hardware truth.
- Readiness: remote activation dispatched by primary main loop (not RSS-stable or Peer.Ping proxy).
- GeniusROS HEAD: 751f086 perf(phase17): async WWAN init, permanent performance standard, MDK A/B benchmark

### GeniusROS (dev-gcc)
- control_center_cold_startup_ms: 1860
- control_center_warm_startup_ms: 3362
- warm_cycle_startup_ms: n=3 median=2954 min=1074 max=2964 all=[1074, 2964, 2954]
- panel_activation_ubuntu_ms: median=8062 all=[257, 266, 8063, 8062, 8069]
- panel_activation_multitasking_ms: median=279 all=[226, 279, 191, 8057, 8058]
- panel_activation_mouse_ms: median=587 all=[472, 490, 587, 8112, 8102]
- control_center_cold_rss_kb: 234408
- panel_activation_timeout_capped: yes
