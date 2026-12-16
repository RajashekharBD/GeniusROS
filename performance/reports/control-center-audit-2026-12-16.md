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
  five reps cost the same. The segfault backtrace (§4) then identified
  the dominant removable cost: four synchronous `.webm`
  `GtkMediaFile`/GstPlay/GL creations per mouse construction.
  Deferring them to idle cut mouse activation 503 ms → ~160 ms
  (measured, §4) — the one profiling-justified optimization applied.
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

## 4. Intermittent segfault under repeated switching — rooted and fixed

Reproduced repeatedly (2 crashes in ~6 pre-fix runs, always on a
multitasking→mouse switch) and captured with a core dump
(`ulimit -c` + wrapper binary; no gdb exists in this environment).
Frame walk + addr2line on the dev binary:

```
main → cc_application_command_line → cc_window_set_active_panel_from_id
  → activate_panel → cc_panel_loader_load_by_name → cc_mouse_panel_init
  → cc_split_row_set_alternative_illustration_resource
  → cc_mask_paintable_set_resource_scaled (cc-mask-paintable.c:455)
  → gtk_media_file_new_for_resource → GstPlay/GstGL context creation
  → SIGSEGV inside libc syscall wrapper (MDK nested software GL)
```

The mouse panel's four `.webm` split-row illustrations built their
GStreamer pipelines + GL contexts **synchronously during panel
construction**, before the window/GTK GL context existed — intermittently
fatal under MDK's nested Mesa rendering, and ~300 ms of the mouse
activation cost. Upstream code, exposed by MDK.

Fix (`geniusros-defer-mask-media.patch`): non-scalable mask media is now
created on idle (latest resource wins, source removed on dispose or when
a scalable resource replaces it), mirroring the existing scalable path
that already waits for the parent widget root. Post-fix: 4 consecutive
core-capture runs (60 panel switches) with **zero segfaults/cores**, and
mouse activation median **503 ms → 156–165 ms**. Deferred media work
lands in the following activation's measurement window (ubuntu rotation
rose ~270→~560 ms): total work is conserved, but panel construction no
longer blocks on pipeline/GL creation and illustrations pop in on idle
after first frame.

Separate pre-existing MDK issue, unfixed and documented: occasionally
(1 of the 4 post-fix runs and earlier runs) a fresh primary stays
unresponsive to remote activation past the 35 s harness deadline with
no crash and ~52 MB RSS — consistent with a nested-compositor
first-frame/present stall in MDK, also seen pre-fix. Re-check on ISO.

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
