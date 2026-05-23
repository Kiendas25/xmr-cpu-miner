#!/usr/bin/env bash
###############################################################################
# start.sh — Start XMRig CPU miner
#
# Usage:
#   ./scripts/start.sh                    # Default config (balanced)
#   ./scripts/start.sh --profile low      # Low-power profile
#   ./scripts/start.sh --profile max      # Max performance profile
#   ./scripts/start.sh --background       # Run in background
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
LOG_DIR="${PROJECT_DIR}/logs"
PID_FILE="${PROJECT_DIR}/.xmrig.pid"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

PROFILE="default"
BACKGROUND=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --profile|-p)  PROFILE="$2"; shift 2 ;;
        --background|-b) BACKGROUND=true; shift ;;
        --help|-h)
            echo "Usage: $0 [--profile default|low|max] [--background]"
            exit 0
            ;;
        *) error "Unknown option: $1" ;;
    esac
done

# Select config file based on profile
case "$PROFILE" in
    default|balanced) CONFIG_FILE="${PROJECT_DIR}/config/config.json" ;;
    low|low-power)    CONFIG_FILE="${PROJECT_DIR}/config/config-low-power.json" ;;
    max|maximum)      CONFIG_FILE="${PROJECT_DIR}/config/config-max-perf.json" ;;
    *)                error "Unknown profile: $PROFILE. Use: default, low, or max" ;;
esac

[[ ! -f "$CONFIG_FILE" ]] && error "Config file not found: $CONFIG_FILE"

# Validate wallet address is set
if grep -q "YOUR_XMR_WALLET_ADDRESS" "$CONFIG_FILE"; then
    echo ""
    error "Please set your XMR wallet address in $CONFIG_FILE first!\n       Replace YOUR_XMR_WALLET_ADDRESS with your actual Monero wallet address.\n       Get a wallet at: https://www.getmonero.org/downloads/"
fi

# Check if already running
if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
    error "Miner is already running (PID: $(cat "$PID_FILE")). Stop it first: ./scripts/stop.sh"
fi

# Find xmrig binary
XMRIG_BIN=""
if command -v xmrig &>/dev/null; then
    XMRIG_BIN="$(command -v xmrig)"
elif [[ -x "/opt/xmrig/xmrig" ]]; then
    XMRIG_BIN="/opt/xmrig/xmrig"
else
    error "XMRig not found. Run: sudo ./scripts/install.sh"
fi

# Create logs directory
mkdir -p "$LOG_DIR"

echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║          XMR CPU Miner — Starting                   ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════╝${NC}"
echo ""
info "Profile:  $PROFILE"
info "Config:   $CONFIG_FILE"
info "Binary:   $XMRIG_BIN"
info "Log dir:  $LOG_DIR"
echo ""

if $BACKGROUND; then
    LOG_FILE="${LOG_DIR}/xmrig-$(date +%Y%m%d-%H%M%S).log"
    info "Starting in background mode..."
    nohup "$XMRIG_BIN" --config="$CONFIG_FILE" --log-file="$LOG_FILE" > /dev/null 2>&1 &
    echo $! > "$PID_FILE"
    info "Miner started (PID: $(cat "$PID_FILE"))"
    info "Log file: $LOG_FILE"
    info "Monitor:  ./scripts/monitor.sh"
    info "Stop:     ./scripts/stop.sh"
else
    info "Starting in foreground mode (Ctrl+C to stop)..."
    echo ""

    # Trap to clean up PID file on exit
    trap 'rm -f "$PID_FILE"; echo ""; info "Miner stopped."' EXIT INT TERM

    "$XMRIG_BIN" --config="$CONFIG_FILE" &
    echo $! > "$PID_FILE"
    wait
fi
