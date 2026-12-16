# Control Center startup benchmark (MDK)

- Date (UTC): 2026-12-16 06:58
- Environment: MDK (WSL2 nested Wayland, host system bus shared)
- Host: Linux 6.18.58.1-microsoft-standard-WSL2 x86_64 GNU/Linux | 12th Gen Intel(R) Core(TM) i7-12700H
- Renderer note: nested compositor software/Vulkan fallback; MDK numbers are not hardware truth.
- Readiness: remote activation dispatched by primary main loop (not RSS-stable or Peer.Ping proxy).
- GeniusROS HEAD: 5d95db8 perf(phase17): WWAN live-attach race fix, CSS provider leak fixes, repeated activation benchmark, CC audit

### GeniusROS (dev-gcc)
- control_center_cold_startup_ms: 1739
- control_center_warm_startup_ms: 3465
- warm_cycle_startup_ms: n=3 median=2877 min=1112 max=2899 all=[2899, 2877, 1112]
- panel_activation_ubuntu_ms: median=8063 all=[8050, 8064, 8065, 8063, 8055]
- panel_activation_multitasking_ms: median=8054 all=[217, 8054, 8054, 8060, 8045]
- panel_activation_mouse_ms: median=8109 all=[269, 8118, 8120, 8109, 8103]
- control_center_cold_rss_kb: 233136
- panel_activation_timeout_capped: yes
