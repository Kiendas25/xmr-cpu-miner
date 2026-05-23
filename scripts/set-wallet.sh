#!/usr/bin/env bash
###############################################################################
# set-wallet.sh — Set your XMR wallet address in all config files
#
# Usage:
#   ./scripts/set-wallet.sh <your-xmr-wallet-address>
#   ./scripts/set-wallet.sh --pool <pool-url> <your-xmr-wallet-address>
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_DIR="${PROJECT_DIR}/config"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

WALLET=""
POOL=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --pool|-p)   POOL="$2"; shift 2 ;;
        --help|-h)
            echo "Usage: $0 [--pool <pool-url>] <xmr-wallet-address>"
            echo ""
            echo "Popular pools:"
            echo "  pool.hashvault.pro:443          (0% fee, global)"
            echo "  pool.supportxmr.com:443         (0.6% fee, global)"
            echo "  xmr-us-east1.nanopool.org:14433 (1% fee, US)"
            echo "  pool.minexmr.com:443            (1% fee, global)"
            echo "  xmrpool.eu:443                  (0.5% fee, EU)"
            exit 0
            ;;
        *)
            if [[ -z "$WALLET" ]]; then
                WALLET="$1"
            else
                error "Unexpected argument: $1"
            fi
            shift
            ;;
    esac
done

[[ -z "$WALLET" ]] && error "Usage: $0 <xmr-wallet-address>"

# Basic wallet address validation (Monero addresses are 95 or 106 chars)
if [[ ${#WALLET} -ne 95 && ${#WALLET} -ne 106 ]]; then
    warn "Address length (${#WALLET}) is unusual for Monero. Standard addresses are 95 chars, integrated are 106."
    read -rp "Continue anyway? (y/N): " confirm
    [[ "$confirm" != "y" && "$confirm" != "Y" ]] && exit 1
fi

# Update all config files
info "Setting wallet address in all config files..."
for config_file in "$CONFIG_DIR"/*.json; do
    if [[ -f "$config_file" ]]; then
        # Replace any existing wallet address (including the placeholder)
        if command -v jq &>/dev/null; then
            tmpfile=$(mktemp)
            jq --arg wallet "$WALLET" '(.pools[] | .user) = $wallet' "$config_file" > "$tmpfile"
            mv "$tmpfile" "$config_file"
        else
            sed -i "s|\"user\": \"[^\"]*\"|\"user\": \"${WALLET}\"|g" "$config_file"
        fi
        info "  Updated: $(basename "$config_file")"
    fi
done

# Update pool if specified
if [[ -n "$POOL" ]]; then
    info "Setting pool to: $POOL"
    for config_file in "$CONFIG_DIR"/*.json; do
        if [[ -f "$config_file" ]] && command -v jq &>/dev/null; then
            tmpfile=$(mktemp)
            jq --arg pool "$POOL" '(.pools[0] | .url) = $pool' "$config_file" > "$tmpfile"
            mv "$tmpfile" "$config_file"
            info "  Updated pool in: $(basename "$config_file")"
        fi
    done
fi

echo ""
info "Done! Wallet address configured."
echo ""
echo "  Next: ./scripts/start.sh"
echo ""
