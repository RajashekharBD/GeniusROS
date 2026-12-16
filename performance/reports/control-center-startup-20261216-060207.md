# Control Center startup benchmark (MDK)

- Date (UTC): 2026-12-16 06:02
- Environment: MDK (WSL2 nested Wayland, host system bus shared)
- Host: Linux 6.18.58.1-microsoft-standard-WSL2 x86_64 GNU/Linux | 12th Gen Intel(R) Core(TM) i7-12700H
- Renderer note: nested compositor software/Vulkan fallback; MDK numbers are not hardware truth.
- Readiness: remote activation dispatched by primary main loop (not RSS-stable or Peer.Ping proxy).
- GeniusROS HEAD: 751f086 perf(phase17): async WWAN init, permanent performance standard, MDK A/B benchmark

### GeniusROS (dev-gcc)
- control_center_cold_startup_ms: 1887
- control_center_warm_startup_ms: 3357
- warm_cycle_startup_ms: n=3 median=2955 min=887 max=3333 all=[887, 3333, 2955]
- panel_activation_ubuntu_ms: median=267 all=[274, 269, 266, 266, 267]
- panel_activation_multitasking_ms: median=231 all=[272, 302, 231, 184, 184]
- panel_activation_mouse_ms: median=503 all=[546, 474, 538, 500, 503]
- control_center_cold_rss_kb: 234524
- panel_activation_timeout_capped: no
