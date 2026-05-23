#!/usr/bin/env bash
###############################################################################
# benchmark.sh — Benchmark your CPU's hashrate with different thread configs
#
# Usage:
#   ./scripts/benchmark.sh              # Quick benchmark (60s)
#   ./scripts/benchmark.sh --duration 120  # Custom duration
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

DURATION=60

while [[ $# -gt 0 ]]; do
    case $1 in
        --duration|-d) DURATION="$2"; shift 2 ;;
        --help|-h)
            echo "Usage: $0 [--duration <seconds>]"
            exit 0
            ;;
        *) shift ;;
    esac
done

# Find xmrig
XMRIG_BIN=""
if command -v xmrig &>/dev/null; then
    XMRIG_BIN="$(command -v xmrig)"
elif [[ -x "/opt/xmrig/xmrig" ]]; then
    XMRIG_BIN="/opt/xmrig/xmrig"
else
    error "XMRig not found. Run: sudo ./scripts/install.sh"
fi

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║       XMR CPU Miner — Benchmark                     ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════╝${NC}"
echo ""

# Print CPU info
info "CPU Information:"
if command -v lscpu &>/dev/null; then
    echo "  Model:   $(lscpu | grep 'Model name' | sed 's/.*:\s*//')"
    echo "  Cores:   $(nproc --all)"
    echo "  Threads: $(lscpu | grep '^CPU(s):' | awk '{print $2}')"
fi
echo ""

info "Running RandomX benchmark for ${DURATION}s..."
info "This will use your CPU at full capacity during the test."
echo ""

# Run XMRig in benchmark mode (stress test with no pool)
"$XMRIG_BIN" --bench=1M --threads=$(nproc) 2>&1 | tail -20

echo ""
info "Benchmark complete!"
echo ""
echo "  Tips for efficiency:"
echo "    - Enable huge pages: sudo sysctl -w vm.nr_hugepages=1280"
echo "    - Close unnecessary apps while mining"
echo "    - For 24/7 mining, use the low-power profile: ./scripts/start.sh --profile low"
echo "    - Monitor temps: ./scripts/monitor.sh --live"
echo ""
