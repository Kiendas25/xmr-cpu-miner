#!/usr/bin/env bash
###############################################################################
# monitor.sh — Monitor XMRig miner status, hashrate, and system resources
#
# Usage:
#   ./scripts/monitor.sh              # One-shot status
#   ./scripts/monitor.sh --live       # Live dashboard (updates every 10s)
#   ./scripts/monitor.sh --json       # Raw JSON from XMRig API
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
PID_FILE="${PROJECT_DIR}/.xmrig.pid"

API_HOST="${XMRIG_API_HOST:-127.0.0.1}"
API_PORT="${XMRIG_API_PORT:-8080}"
API_URL="http://${API_HOST}:${API_PORT}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

MODE="oneshot"
while [[ $# -gt 0 ]]; do
    case $1 in
        --live|-l)   MODE="live"; shift ;;
        --json|-j)   MODE="json"; shift ;;
        --help|-h)
            echo "Usage: $0 [--live] [--json]"
            exit 0
            ;;
        *) shift ;;
    esac
done

# ── Check if miner is running ───────────────────────────────────────────────
is_running() {
    if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
        return 0
    fi
    if pgrep -x xmrig >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

# ── Fetch API data ──────────────────────────────────────────────────────────
fetch_api() {
    local endpoint="${1:-/2/summary}"
    curl -sf --connect-timeout 3 "${API_URL}${endpoint}" 2>/dev/null || echo ""
}

# ── Format hashrate ─────────────────────────────────────────────────────────
format_hashrate() {
    local hr="$1"
    if [[ -z "$hr" || "$hr" == "null" ]]; then
        echo "0.00 H/s"
        return
    fi

    local hr_int="${hr%.*}"
    if [[ $hr_int -ge 1000000 ]]; then
        printf "%.2f MH/s" "$(echo "$hr / 1000000" | bc -l 2>/dev/null || echo 0)"
    elif [[ $hr_int -ge 1000 ]]; then
        printf "%.2f KH/s" "$(echo "$hr / 1000" | bc -l 2>/dev/null || echo 0)"
    else
        printf "%.2f H/s" "$hr"
    fi
}

# ── Format uptime ───────────────────────────────────────────────────────────
format_uptime() {
    local secs="$1"
    if [[ -z "$secs" || "$secs" == "null" ]]; then
        echo "N/A"
        return
    fi

    local days=$((secs / 86400))
    local hours=$(( (secs % 86400) / 3600 ))
    local mins=$(( (secs % 3600) / 60 ))

    if [[ $days -gt 0 ]]; then
        printf "%dd %dh %dm" "$days" "$hours" "$mins"
    elif [[ $hours -gt 0 ]]; then
        printf "%dh %dm" "$hours" "$mins"
    else
        printf "%dm" "$mins"
    fi
}

# ── Get system stats ────────────────────────────────────────────────────────
get_cpu_usage() {
    if command -v mpstat &>/dev/null; then
        mpstat 1 1 2>/dev/null | awk '/Average/ {printf "%.1f%%", 100 - $NF}'
    elif [[ -f /proc/stat ]]; then
        # Simple /proc/stat based calculation
        local cpu1 cpu2
        cpu1=$(head -1 /proc/stat)
        sleep 1
        cpu2=$(head -1 /proc/stat)
        echo "$cpu1" "$cpu2" | awk '{
            idle1=$5; total1=$2+$3+$4+$5+$6+$7+$8
        } END {
            idle2=$13; total2=$10+$11+$12+$13+$14+$15+$16
            printf "%.1f%%", 100 * (1 - (idle2-idle1)/(total2-total1))
        }' 2>/dev/null || echo "N/A"
    else
        echo "N/A"
    fi
}

get_cpu_temp() {
    if [[ -f /sys/class/thermal/thermal_zone0/temp ]]; then
        local temp=$(cat /sys/class/thermal/thermal_zone0/temp)
        printf "%.1f°C" "$(echo "$temp / 1000" | bc -l)"
    elif command -v sensors &>/dev/null; then
        sensors 2>/dev/null | grep -i 'Package\|Core 0' | head -1 | awk '{print $3}' | tr -d '+'
    else
        echo "N/A"
    fi
}

get_memory_usage() {
    if command -v free &>/dev/null; then
        free -m | awk '/Mem:/ {printf "%dMB / %dMB (%.0f%%)", $3, $2, $3/$2*100}'
    else
        echo "N/A"
    fi
}

# ── Display dashboard ───────────────────────────────────────────────────────
display_status() {
    local summary backends

    summary=$(fetch_api "/2/summary")
    backends=$(fetch_api "/2/backends")

    if [[ -z "$summary" ]]; then
        echo -e "${RED}Could not connect to XMRig API at ${API_URL}${NC}"
        echo "Make sure the miner is running with HTTP API enabled."
        return 1
    fi

    # Parse JSON
    local hashrate_10s hashrate_60s hashrate_15m
    local accepted rejected uptime pool algo
    local cpu_brand cpu_threads difficulty

    hashrate_10s=$(echo "$summary" | jq -r '.hashrate.total[0] // 0' 2>/dev/null)
    hashrate_60s=$(echo "$summary" | jq -r '.hashrate.total[1] // 0' 2>/dev/null)
    hashrate_15m=$(echo "$summary" | jq -r '.hashrate.total[2] // 0' 2>/dev/null)
    accepted=$(echo "$summary" | jq -r '.results.shares_good // 0' 2>/dev/null)
    rejected=$(echo "$summary" | jq -r '(.results.shares_total // 0) - (.results.shares_good // 0)' 2>/dev/null)
    uptime=$(echo "$summary" | jq -r '.uptime // 0' 2>/dev/null)
    pool=$(echo "$summary" | jq -r '.connection.pool // "N/A"' 2>/dev/null)
    algo=$(echo "$summary" | jq -r '.algo // "N/A"' 2>/dev/null)
    cpu_brand=$(echo "$summary" | jq -r '.cpu.brand // "N/A"' 2>/dev/null)
    difficulty=$(echo "$summary" | jq -r '.connection.diff // 0' 2>/dev/null)

    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║              XMR CPU Miner — Dashboard                        ║${NC}"
    echo -e "${CYAN}╠════════════════════════════════════════════════════════════════╣${NC}"
    echo -e "${CYAN}║${NC}                                                                ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}  ${BOLD}Hashrate${NC}                                                     ${CYAN}║${NC}"
    printf  "${CYAN}║${NC}    10s:  ${GREEN}%-20s${NC}                              ${CYAN}║${NC}\n" "$(format_hashrate "$hashrate_10s")"
    printf  "${CYAN}║${NC}    60s:  ${GREEN}%-20s${NC}                              ${CYAN}║${NC}\n" "$(format_hashrate "$hashrate_60s")"
    printf  "${CYAN}║${NC}    15m:  ${GREEN}%-20s${NC}                              ${CYAN}║${NC}\n" "$(format_hashrate "$hashrate_15m")"
    echo -e "${CYAN}║${NC}                                                                ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}  ${BOLD}Mining${NC}                                                       ${CYAN}║${NC}"
    printf  "${CYAN}║${NC}    Pool:       %-45s  ${CYAN}║${NC}\n" "$pool"
    printf  "${CYAN}║${NC}    Algorithm:  %-45s  ${CYAN}║${NC}\n" "$algo"
    printf  "${CYAN}║${NC}    Difficulty: %-45s  ${CYAN}║${NC}\n" "$difficulty"
    printf  "${CYAN}║${NC}    Accepted:   ${GREEN}%-10s${NC}  Rejected: ${RED}%-20s${NC}  ${CYAN}║${NC}\n" "$accepted" "$rejected"
    printf  "${CYAN}║${NC}    Uptime:     %-45s  ${CYAN}║${NC}\n" "$(format_uptime "$uptime")"
    echo -e "${CYAN}║${NC}                                                                ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}  ${BOLD}System${NC}                                                       ${CYAN}║${NC}"
    printf  "${CYAN}║${NC}    CPU:        %-45s  ${CYAN}║${NC}\n" "$cpu_brand"
    printf  "${CYAN}║${NC}    CPU Temp:   %-45s  ${CYAN}║${NC}\n" "$(get_cpu_temp)"
    printf  "${CYAN}║${NC}    Memory:     %-45s  ${CYAN}║${NC}\n" "$(get_memory_usage)"
    echo -e "${CYAN}║${NC}                                                                ${CYAN}║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

# ── Main ────────────────────────────────────────────────────────────────────
main() {
    if ! is_running; then
        echo -e "${YELLOW}Miner is not running.${NC} Start it with: ./scripts/start.sh"
        exit 1
    fi

    case "$MODE" in
        json)
            fetch_api "/2/summary" | jq . 2>/dev/null || echo "Could not fetch API data"
            ;;
        live)
            echo "Live monitoring (Ctrl+C to exit)..."
            while true; do
                clear
                display_status || exit 1
                echo -e "  ${YELLOW}Refreshing every 10 seconds... (Ctrl+C to exit)${NC}"
                sleep 10
            done
            ;;
        oneshot)
            display_status
            ;;
    esac
}

main "$@"
