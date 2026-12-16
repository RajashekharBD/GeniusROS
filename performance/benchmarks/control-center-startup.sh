#!/usr/bin/env bash
set -euo pipefail

# Control Center startup A/B benchmark (MDK only; see performance/README.md).
# Reuses scripts/test-desktop-panel.sh --measure-performance, which prints
# monotonic cold/warm/cycle startups and panel activation times, then
# summarises medians into a dated report under performance/reports/.
# GeniusROS binary: ./scripts/dev-build-gcc.sh must have run first.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOG="${ROOT_DIR}/build/logs/test-desktop-panel.log"
REPORTS="${ROOT_DIR}/performance/reports"
mkdir -p "${REPORTS}"

MODE="both"
for arg in "$@"; do
  case "${arg}" in
    --geniusros-only) MODE="geniusros" ;;
    --stock-only) MODE="stock" ;;
    --both) MODE="both" ;;
    *) echo "Usage: $0 [--both|--geniusros-only|--stock-only]" >&2; exit 1 ;;
  esac
done

summarise() {
  local label="$1"
  python3 - "$LOG" "$label" <<'PY'
import re, statistics, sys
log = open(sys.argv[1], errors="replace").read()
label = sys.argv[2]
def vals(pat):
    return [int(x) for x in re.findall(pat, log)]
def one(name, pat):
    m = re.search(pat, log)
    return m.group(1) if m else "n/a"
cycles = vals(r"warm_cycle_\d+_startup_ms: (\d+)")
acts = {p: vals(rf"panel_activation_{p}(?:_rep\d+)?_ms: (\d+)") for p in ("ubuntu", "multitasking", "mouse")}
print(f"\n### {label}")
print(f"- control_center_cold_startup_ms: {one('cold', r'control_center_cold_startup_ms: (\d+)')}")
print(f"- control_center_warm_startup_ms: {one('warm', r'control_center_warm_startup_ms: (\d+)')}")
if cycles:
    print(f"- warm_cycle_startup_ms: n={len(cycles)} median={statistics.median(cycles):.0f} "
          f"min={min(cycles)} max={max(cycles)} all={cycles}")
else:
    print("- warm_cycle_startup_ms: n/a")
for panel, v in acts.items():
    if v:
        print(f"- panel_activation_{panel}_ms: median={statistics.median(v):.0f} all={v}")
print(f"- control_center_cold_rss_kb: {one('rss', r'control_center_cold_rss_kb: (\d+)')}")
print(f"- panel_activation_timeout_capped: {'yes' if any(x >= 8000 for vs in acts.values() for x in vs) else 'no'}")
PY
}

run_one() {
  local label="$1"; shift
  echo "=== MDK Control Center benchmark: ${label} ==="
  "${ROOT_DIR}/scripts/test-desktop-panel.sh" "$@" --measure-performance >/dev/null 2>&1 || true
  if [[ ! -f "${LOG}" ]]; then
    echo "ERROR: MDK log not found at ${LOG}" >&2
    exit 1
  fi
  summarise "${label}" | tee -a "${REPORT}"
}

REPORT="${REPORTS}/control-center-startup-$(date +%Y%m%d-%H%M%S).md"
{
  echo "# Control Center startup benchmark (MDK)"
  echo
  echo "- Date (UTC): $(date -u '+%Y-%m-%d %H:%M')"
  echo "- Environment: MDK (WSL2 nested Wayland, host system bus shared)"
  echo "- Host: $(uname -srmo) | $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//')"
  echo "- Renderer note: nested compositor software/Vulkan fallback; MDK numbers are not hardware truth."
  echo "- Readiness: remote activation dispatched by primary main loop (not RSS-stable or Peer.Ping proxy)."
  git -C "${ROOT_DIR}" log --oneline -1 | sed 's/^/- GeniusROS HEAD: /'
} > "${REPORT}"

case "${MODE}" in
  geniusros) run_one "GeniusROS (dev-gcc)" --dev-gcc ;;
  stock) run_one "Stock Ubuntu" --gcc-bin=/usr/bin/gnome-control-center ;;
  both)
    run_one "GeniusROS (dev-gcc)" --dev-gcc
    run_one "Stock Ubuntu" --gcc-bin=/usr/bin/gnome-control-center
    ;;
esac

echo
echo "Report: ${REPORT}"
