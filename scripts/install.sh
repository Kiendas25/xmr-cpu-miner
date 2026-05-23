#!/usr/bin/env bash
###############################################################################
# install.sh — Install XMRig CPU Miner from official releases
#
# Supports: Ubuntu/Debian, Fedora/CentOS/RHEL, Arch, macOS
# Usage:    sudo ./scripts/install.sh
###############################################################################
set -euo pipefail

XMRIG_VERSION="${XMRIG_VERSION:-6.21.3}"
INSTALL_DIR="${INSTALL_DIR:-/opt/xmrig}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

# ── Detect OS & Architecture ────────────────────────────────────────────────
detect_platform() {
    local os arch
    os="$(uname -s)"
    arch="$(uname -m)"

    case "$os" in
        Linux)  PLATFORM="linux" ;;
        Darwin) PLATFORM="macos" ;;
        *)      error "Unsupported OS: $os" ;;
    esac

    case "$arch" in
        x86_64|amd64)  ARCH="x64" ;;
        aarch64|arm64) ARCH="arm64" ;;
        *)             error "Unsupported architecture: $arch" ;;
    esac

    info "Detected platform: ${PLATFORM}-${ARCH}"
}

# ── Install system dependencies ─────────────────────────────────────────────
install_deps() {
    info "Installing dependencies..."
    if command -v apt-get &>/dev/null; then
        apt-get update -qq
        apt-get install -y -qq wget tar jq curl hwloc libhwloc-dev >/dev/null 2>&1
    elif command -v dnf &>/dev/null; then
        dnf install -y -q wget tar jq curl hwloc hwloc-devel >/dev/null 2>&1
    elif command -v yum &>/dev/null; then
        yum install -y -q wget tar jq curl hwloc hwloc-devel >/dev/null 2>&1
    elif command -v pacman &>/dev/null; then
        pacman -Sy --noconfirm wget tar jq curl hwloc >/dev/null 2>&1
    elif command -v brew &>/dev/null; then
        brew install wget jq curl hwloc >/dev/null 2>&1
    else
        warn "Could not detect package manager. Please install: wget, tar, jq, curl, hwloc manually."
    fi
}

# ── Download & Install XMRig ────────────────────────────────────────────────
install_xmrig() {
    local tarball url tmpdir

    if [[ "$PLATFORM" == "macos" ]]; then
        tarball="xmrig-${XMRIG_VERSION}-macos-${ARCH}.tar.gz"
    else
        tarball="xmrig-${XMRIG_VERSION}-linux-static-${ARCH}.tar.gz"
    fi

    url="https://github.com/xmrig/xmrig/releases/download/v${XMRIG_VERSION}/${tarball}"

    info "Downloading XMRig v${XMRIG_VERSION}..."
    tmpdir="$(mktemp -d)"
    wget -q --show-progress -O "${tmpdir}/${tarball}" "$url" || error "Download failed. Check version or network."

    info "Extracting to ${INSTALL_DIR}..."
    mkdir -p "$INSTALL_DIR"
    tar -xzf "${tmpdir}/${tarball}" -C "$INSTALL_DIR" --strip-components=1

    chmod +x "${INSTALL_DIR}/xmrig"
    rm -rf "$tmpdir"

    # Symlink to PATH
    ln -sf "${INSTALL_DIR}/xmrig" /usr/local/bin/xmrig 2>/dev/null || true

    info "XMRig installed at: ${INSTALL_DIR}/xmrig"
}

# ── Enable huge pages (Linux only, big performance boost) ────────────────────
setup_hugepages() {
    if [[ "$PLATFORM" != "linux" ]]; then return; fi

    info "Enabling huge pages for better mining performance..."
    if sysctl -w vm.nr_hugepages=1280 >/dev/null 2>&1; then
        # Persist across reboots
        if ! grep -q "vm.nr_hugepages" /etc/sysctl.conf 2>/dev/null; then
            echo "vm.nr_hugepages=1280" >> /etc/sysctl.conf
        fi
        info "Huge pages enabled (1280 x 2MB = 2.5GB)"
    else
        warn "Could not enable huge pages. Mining will work but at reduced performance."
    fi
}

# ── MSR mod (Linux only, RandomX boost ~10-15%) ─────────────────────────────
setup_msr() {
    if [[ "$PLATFORM" != "linux" ]]; then return; fi

    if [[ -f "${INSTALL_DIR}/randomx_boost.sh" ]]; then
        info "Running RandomX MSR boost script..."
        bash "${INSTALL_DIR}/randomx_boost.sh" 2>/dev/null || warn "MSR mod not available (VM or restricted kernel). Mining will still work."
    fi
}

# ── Create systemd service (optional, Linux only) ───────────────────────────
create_systemd_service() {
    if [[ "$PLATFORM" != "linux" ]] || ! command -v systemctl &>/dev/null; then return; fi

    local project_dir
    project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

    info "Creating systemd service: xmrig-miner.service"
    cat > /etc/systemd/system/xmrig-miner.service <<EOF
[Unit]
Description=XMRig Monero CPU Miner
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=${INSTALL_DIR}/xmrig --config=${project_dir}/config/config.json
Restart=on-failure
RestartSec=15
Nice=10
CPUWeight=50

# Security hardening
NoNewPrivileges=true
ProtectSystem=strict
ReadWritePaths=${project_dir}/logs
PrivateTmp=true

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    info "Systemd service created. Enable with: sudo systemctl enable --now xmrig-miner"
}

# ── CPU info summary ────────────────────────────────────────────────────────
print_cpu_info() {
    info "──── CPU Information ────"
    if command -v lscpu &>/dev/null; then
        echo "  Model:   $(lscpu | grep 'Model name' | sed 's/.*:\s*//')"
        echo "  Cores:   $(nproc --all)"
        echo "  Threads: $(lscpu | grep '^CPU(s):' | awk '{print $2}')"
    elif [[ "$PLATFORM" == "macos" ]]; then
        echo "  Model:   $(sysctl -n machdep.cpu.brand_string)"
        echo "  Cores:   $(sysctl -n hw.physicalcpu)"
        echo "  Threads: $(sysctl -n hw.logicalcpu)"
    fi
    echo ""
}

# ── Main ────────────────────────────────────────────────────────────────────
main() {
    echo ""
    echo "╔══════════════════════════════════════════════════════╗"
    echo "║       XMR CPU Miner — Installation Script           ║"
    echo "╚══════════════════════════════════════════════════════╝"
    echo ""

    [[ $EUID -ne 0 ]] && error "Please run with sudo: sudo ./scripts/install.sh"

    detect_platform
    install_deps
    install_xmrig
    setup_hugepages
    setup_msr
    create_systemd_service
    print_cpu_info

    echo ""
    info "✔ Installation complete!"
    echo ""
    echo "  Next steps:"
    echo "    1. Edit config/config.json with your wallet address"
    echo "    2. Run: ./scripts/start.sh"
    echo "    3. Monitor: ./scripts/monitor.sh"
    echo ""
}

main "$@"
