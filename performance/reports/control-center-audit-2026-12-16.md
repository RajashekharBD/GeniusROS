# Control Center audit + profiling — MDK, 2026-12-16

Environment: MDK (WSL2 nested Wayland, software/Vulkan-fallback rendering,
host system bus shared). Binaries: GeniusROS dev-gcc at HEAD `751f086`
plus the patches in this change; stock `/usr/bin/gnome-control-center`
for the earlier A/B (`control-center-startup-2026-12-16.md`). Independent
confirmation run: `control-center-startup-20261216-054735.md` (cold
2445 ms, warm-cycle median 1084 ms, activations 112/230/451 ms, cold RSS
237080 kB, no timeouts). **Interactive visual validation by the user is
still pending; no ISO was rebuilt.**

## 1. WWAN async race — fixed

`geniusros-async-wwan-init.patch` now:

- Single-flight discovery (`wwan_ensure_mm_manager_async`): one
  in-flight `g_bus_get` → `mm_manager_new` chain, owned by a real
  app-lifetime `GCancellable`; `G_IO_ERROR_CANCELLED` is distinguished
  from real errors (silent return vs warn + hide). Callbacks hold no
  panel references — only app-singleton/storage state — so disposing a
  panel mid-lookup cannot dangle.
- `wwan_panel_attach_mm_manager()` is idempotent, takes the panel's own
  ref (existing dispose clears it), connects `object-added/removed`
  via `g_signal_connect_object` (auto-disconnect on panel dispose),
  then refreshes devices + view.
- On completion, `wwan_attach_mm_manager_to_visible_panel()` finds the
  active panel via `gtk_application_get_windows` + `CcShell` and
  attaches in place — **no close/reopen**. Panel init with no manager
  yet calls the same ensure (also retries after a failed attempt).
- Storage add-once respected (defensive `has_object` check before
  `cc_object_storage_add_object`, which asserts on double-add).
- Upstream `g_warn_if_reached()` in the missing-manager branch removed:
  pending async discovery is an expected state, not a bug.

Known remainder (upstream, deferred): `cc_wwan_panel_init` still creates
the Rfkill proxy synchronously (`cc_object_storage_create_dbus_proxy_sync`).
In production gsd-rfkill answers fast; in MDK it activates on the session
bus. Converting it means restructuring `cc_wwan_panel_update_view`
caching — hardware-dependent, decide on ISO evidence, not MDK.

## 2. Repeated panel activations (n=5, rotating — every sample constructs)

Harness now rotates multitasking→mouse→ubuntu ×5 (consecutive repeats of
the same panel would hit the `cc-window` no-op shortcut and only measure
remote forwarding). GeniusROS medians across three runs:

| Run | ubuntu | multitasking | mouse |
|---|---|---|---|
| 05:54 pre-provider-fix | 281 ms | 224 ms | 533 ms |
| 05:57 clean repeat | 309 ms | 214 ms | 504 ms |
| 06:02 post-provider-fix | 267 ms | 231 ms | 503 ms |

Mouse is consistently ~500 ms, ~2× multitasking (~220 ms) and above
ubuntu (~280 ms), with tight spreads (±10 %). Single-sample numbers from
before (112/230/451 ms) were the same-panel shortcut for ubuntu and
first-construction for the others — not comparable; ignore them.

## 3. Profiling: startup overhead and mouse activation

Tools: Sysprof and Perf are **not installed** (checked host and
build chroot) and were not installed (host-modification and no-profilers-
in-ISO rules). Used instead: CC verbose timestamps available in-tree,
the harness phase timings, and an env-gated `strace -f -tt` wrap of the
warm primary (`GENIUSROS_STRACE=<path>`, off by default; trace deleted
after analysis, magnitudes distorted ×3–7 but syscall mix comparable).

Findings:

- **Mouse delta is userspace construction, not syscalls.** Whole-life
  trace (719k lines): only 2402 `openat`, no `/dev/input` enumeration
  (1× `/sys/class/input/`), 123 icon opens. Under strace, mouse
  activation inflated ×7 vs multitasking ×2.8 — many more userspace
  operations (template instantiation, `setup_dialog` binds,
  `cc_mouse_test_new()` window+template+image), not more kernel time.
  `GsdDeviceManager` is a singleton (first activation only), yet all
  five reps cost the same — so per-activation panel construction
  (template + test dialog + ~15 binds + our gesture binds) dominates.
- **Provider leaks (fixed, benefit bounded):** every `CcMouseTest`
  construction added a display CSS provider never removed (upstream),
  and our multitasking preview provider did the same per activation.
  Fixed: mouse-test provider is now a process-lifetime singleton
  (`geniusros-mouse-test-provider.patch`); multitasking preview provider
  is removed from the display in finalize
  (`geniusros-window-controls.patch`). Within n=5 the mouse median did
  not measurably drop (503 vs 504/533 ms — providers are small);
  the fix bounds growth/leak instead of claiming a latency win.
- **Startup overhead split (MDK):** cold runs vary 1744–4395 ms by
  machine state (page/icon caches in the fresh isolated HOME). Warm
  cycles across runs: 887–3333 ms — the readiness probe itself
  (remote process spawn + GTK init, 5 s timeout quantum) plus periodic
  DING restarts in the nested shell add variance that tight activation
  medians don't show. First-frame presentation in the nested
  software-rendered compositor is part of every launch number here and
  cannot be separated from app construction without Sysprof on a real
  compositor — deferred to ISO/VBox.
- **RSS growth across repeated switches:** CC VmRSS grew
  ~484→687 MB over 15 activations in MDK (shell flat ~335 MB). Panels
  are replaced, not retained, by `activate_panel`; likely MDK GL/texture
  and icon/pixbuf cache retention under software rendering. Stock
  comparison attempt (06:03) was invalid: stock's warm primary never
  left the WWAN sync block (host activation queue backlog from many
  runs; all activations capped, run interrupted) — see §5. Re-measure
  RSS/PSS on ISO before treating this as an app leak.

## 4. Open issue: intermittent segfault under repeated switching

One of four repeated-activation runs (05:55:50) segfaulted in the warm
primary immediately after multitasking rep3, during the following
mouse activation (`bash: 47436 Segmentation fault … gnome-control-center
ubuntu`, log retained in `control-center-startup-20261216-055550.md`'s
session log). Not reproduced in the two runs after the provider fixes.
No core/backtrace is available in WSL (no coredump service, no gdb
session captured). **Status: unresolved, not claimed fixed.** Next step
is reproduction with a core on ISO/VBox interactive session; suspects
are panel-switch disposal races (pre-existing GeniusROS multitasking
code) — do not ship a speculative fix.

## 5. UI/UX + permanent-standards audit (GeniusROS CC surfaces)

Verified by grep over `patches/gnome-control-center/*.patch` plus the
Phase 15–17 code:

| Check | Result |
|---|---|
| Raw `&` in added titles/subtitles/labels (Pango blanking) | none |
| `*_sync` D-Bus/proxy/file calls added | none (only removed upstream lines) |
| Binds on delayed `gnome_shell_settings` instance | none; all GeniusROS settings are dedicated immediate-mode `g_settings_new_full` |
| Display CSS providers added per construction | fixed (§3); settings-theme provider is app-singleton at startup |
| Polling / added timers | none added |
| Duplicate components | none — native ubuntu/multitasking/mouse panels extended in place |
| Light/dark + HC theme CSS (Phase 17) | present (`geniusros-settings-theme.patch`); final visual contrast confirmation pending user interactive pass |
| Accessibility structures | native Adw rows/switches/sliders retained; no functionality removed in any optimization here |

`AGENTS.md` §7 now records the two durable lessons (attach-to-visible
async completions; singleton-or-removed display providers).

## 6. MDK limitations and deferred decisions

- MDK ≠ hardware: nested software rendering, DING restart churn every
  ~3 s, host system-bus activation latency (variable fast-fail vs 25 s
  timeout, worsened by accumulated orphaned activation requests across
  benchmark runs — stock comparisons degrade the longer the host bus
  has been hammered; reboot/restart host bus before trusting stock
  numbers).
- Startup/warm numbers carry probe-process overhead (remote GTK spawn)
  and 5 s probe quantum; activation medians (n=5) are the reliable
  panel-switch metric.
- Deferred to ISO/physical hardware: mouse-panel construction diet
  (only if real-hardware panel switching also misses target), Rfkill
  proxy async conversion, RSS/PSS leak verdict, segfault root cause,
  compiler O2/LTO/PGO experiments, boot-path work. Per instruction: no
  ISO rebuild and no Phase 18 until interactive validation completes.
