# Control Center startup benchmark (MDK)

- Date (UTC): 2026-12-16 06:53
- Environment: MDK (WSL2 nested Wayland, host system bus shared)
- Host: Linux 6.18.58.1-microsoft-standard-WSL2 x86_64 GNU/Linux | 12th Gen Intel(R) Core(TM) i7-12700H
- Renderer note: nested compositor software/Vulkan fallback; MDK numbers are not hardware truth.
- Readiness: remote activation dispatched by primary main loop (not RSS-stable or Peer.Ping proxy).
- GeniusROS HEAD: 5d95db8 perf(phase17): WWAN live-attach race fix, CSS provider leak fixes, repeated activation benchmark, CC audit

### GeniusROS (dev-gcc)
- control_center_cold_startup_ms: 1969
- control_center_warm_startup_ms: 3817
- warm_cycle_startup_ms: n=3 median=2969 min=2956 max=3059 all=[3059, 2956, 2969]
- panel_activation_ubuntu_ms: median=264 all=[256, 264, 263, 276, 282]
- panel_activation_multitasking_ms: median=192 all=[214, 300, 188, 187, 192]
- panel_activation_mouse_ms: median=513 all=[484, 507, 513, 603, 570]
- control_center_cold_rss_kb: 237404
- panel_activation_timeout_capped: no
