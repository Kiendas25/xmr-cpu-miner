#!/usr/bin/env bash
###############################################################################
# stop.sh — Stop the XMRig miner gracefully
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
PID_FILE="${PROJECT_DIR}/.xmrig.pid"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }

if [[ -f "$PID_FILE" ]]; then
    PID=$(cat "$PID_FILE")
    if kill -0 "$PID" 2>/dev/null; then
        info "Stopping miner (PID: $PID)..."
        kill "$PID"

        # Wait up to 10 seconds for graceful shutdown
        for i in $(seq 1 10); do
            if ! kill -0 "$PID" 2>/dev/null; then
                break
            fi
            sleep 1
        done

        # Force kill if still running
        if kill -0 "$PID" 2>/dev/null; then
            warn "Graceful shutdown timed out, force killing..."
            kill -9 "$PID" 2>/dev/null || true
        fi

        rm -f "$PID_FILE"
        info "Miner stopped."
    else
        warn "PID $PID is not running. Cleaning up stale PID file."
        rm -f "$PID_FILE"
    fi
else
    # Try to find and kill any xmrig process
    if pgrep -x xmrig >/dev/null 2>&1; then
        warn "No PID file found, but xmrig is running. Killing all xmrig processes..."
        pkill -x xmrig || true
        info "Done."
    else
        info "Miner is not running."
    fi
fi
