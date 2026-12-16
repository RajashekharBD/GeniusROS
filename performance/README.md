# GeniusROS Performance Framework (development-only)

Permanent rules live in `AGENTS.md` §7; the gate checklist is
`docs/feature-validation-checklist.md` §7–8. This directory holds the
reproducible definitions and dated results those rules require. Nothing
here ships in the production ISO, and nothing here runs as a daemon.

## Layout

```text
performance/
├── README.md                    # this file: methodology, targets, tools
├── benchmarks/
│   └── control-center-startup.sh  # MDK A/B: GeniusROS vs stock Control Center
└── reports/
    └── *.md                     # dated, environment-labelled results (tracked)
```

Subdirectories (`boot/`, `memory/`, `cpu/`, …) are **not** created until a
real benchmark or tool lives there — no empty placeholder trees. Raw
traces (perf/sysprof/heaptrack output) stay out of Git via `.gitignore`.

## What is measured

- Cold and warm application startup; first visible **and responsive** window.
  Responsive means the main loop dispatches work (a remote GApplication
  activation answered by the primary, in the MDK harness) — stable RSS
  alone, and D-Bus `Peer.Ping` (connection-thread answered), are false
  ready signals while a process is blocked in a synchronous service call.
- Panel-switching / activation latency.
- Desktop readiness (environment preparation, shell launch → Wayland ready).
- Idle and active CPU; RSS (PSS where available); frame timing/dropped
  frames; storage I/O where relevant.
- Repeated-operation stability and leak growth (RSS/actors/signals across
  open/close cycles).

Timing uses monotonic high-resolution clocks (`CLOCK_MONOTONIC` /
`time.monotonic_ns()`). Report **median and spread of repeated runs**, never
a single sample. Every report records hardware/VM, software versions,
renderer, and test conditions, and is labelled **MDK**, **VirtualBox**, or
**physical hardware**. An MDK number is never presented as hardware truth.

## Targets (engineering goals, not verified results)

| Metric | Target |
|---|---|
| Boot to login (SSD hardware) | 5–10 s |
| Idle RAM | 1–1.5 GB |
| Idle CPU | 0–2 % |
| Files warm launch | < 300 ms |
| Settings warm launch | < 500 ms |
| Settings cold launch | < 1.5 s |
| Panel switching | < 100 ms where practical |
| Desktop rendering | smooth at display refresh rate |

## Tools (use what exists; do not ship profilers in the ISO)

| Tool | Use |
|---|---|
| Sysprof | GNOME/GTK sampling |
| Perf | CPU/kernel profiling |
| Strace | blocking syscalls, service-call delays |
| Heaptrack / Valgrind | memory investigations |
| Hyperfine | CLI benchmarks |
| bpftrace / eBPF | advanced system tracing |
| `systemd-analyze` | boot critical path (its roadmap phase) |
| MangoHud | GPU/gaming frame data |
| PowerTOP | power consumption |

## Source-level rules this framework enforces

Profile first, then fix. Prefer lazy loading, async/deferred init,
efficient caching/invalidation, and reduced main-thread blocking. Never
add `*_sync` D-Bus/proxy/file calls to `*_static_init_func`, panel init, or
application startup without measured justification. Do not remove
functionality or accessibility to improve a benchmark number.

## Compiler and boot investigations (later roadmap phases, measured)

Ubuntu flags + hardening are the baseline. O2/LTO/PGO are investigated
per-component with before/after benchmarks (BOLT only with a proven
workload); never globally `-O3`/`-Ofast`/`-march=native`. Boot/session
work (systemd critical path, initramfs size, ZRAM, PSI, cgroups v2,
systemd-oomd, GPU/power) happens in its existing roadmap phase via native
mechanisms — no competing resource managers, no blindly disabled services.

## Running the Control Center benchmark

```bash
./performance/benchmarks/control-center-startup.sh            # GeniusROS + stock
./performance/benchmarks/control-center-startup.sh --geniusros-only
./performance/benchmarks/control-center-startup.sh --stock-only
```

Each run drives `./scripts/test-desktop-panel.sh --measure-performance`
in MDK (add `./scripts/dev-build-gcc.sh` first for the GeniusROS binary),
which reports cold/warm/cycle startups and panel activations with
monotonic timings, then writes a dated report under `performance/reports/`.
