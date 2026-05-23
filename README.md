# XMR CPU Miner

A simple, efficient setup for mining **Monero (XMR)** on your home devices using [XMRig](https://github.com/xmrig/xmrig). Monero uses the **RandomX** algorithm which is designed for CPU mining — no expensive GPU required.

## Quick Start

```bash
# 1. Install XMRig and dependencies
sudo ./scripts/install.sh

# 2. Set your Monero wallet address
./scripts/set-wallet.sh YOUR_XMR_WALLET_ADDRESS

# 3. Start mining
./scripts/start.sh
```

> Don't have a wallet? Get one at [getmonero.org](https://www.getmonero.org/downloads/) or use [Cake Wallet](https://cakewallet.com/) (mobile).

## Mining Profiles

Three power profiles to match your needs:

| Profile | Usage | CPU Threads | Command |
|---------|-------|-------------|---------|
| **Balanced** (default) | Daily use + mining | ~75% | `./scripts/start.sh` |
| **Low Power** | Browse/work while mining | ~50% | `./scripts/start.sh --profile low` |
| **Max Performance** | Dedicated mining rig | 100% | `./scripts/start.sh --profile max` |

## Scripts

| Script | Description |
|--------|-------------|
| `scripts/install.sh` | Installs XMRig, huge pages, systemd service |
| `scripts/start.sh` | Start the miner (foreground or background) |
| `scripts/stop.sh` | Stop the miner gracefully |
| `scripts/monitor.sh` | Dashboard with hashrate, shares, temps |
| `scripts/set-wallet.sh` | Set wallet address across all configs |
| `scripts/benchmark.sh` | Benchmark your CPU's hashrate |

## Monitoring

```bash
# One-shot status
./scripts/monitor.sh

# Live dashboard (updates every 10s)
./scripts/monitor.sh --live

# Raw JSON (for scripting)
./scripts/monitor.sh --json
```

## Background Mining

```bash
# Start in background
./scripts/start.sh --background

# Check status
./scripts/monitor.sh

# Stop
./scripts/stop.sh
```

## Run as System Service

After installation, XMRig is registered as a systemd service:

```bash
# Enable and start on boot
sudo systemctl enable --now xmrig-miner

# Check status
sudo systemctl status xmrig-miner

# View logs
sudo journalctl -u xmrig-miner -f
```

## Performance Tips

1. **Enable huge pages** (done automatically by install script)
   ```bash
   sudo sysctl -w vm.nr_hugepages=1280
   ```

2. **MSR mod** — gives ~10-15% boost on supported CPUs (done by install script on compatible systems)

3. **Close unnecessary apps** while mining to free up CPU resources

4. **Monitor temperatures** — keep CPU below 85°C for longevity
   ```bash
   ./scripts/monitor.sh --live
   ```

5. **Use low-power profile** for 24/7 mining to reduce power costs and heat

## Pool Configuration

Default pool: [HashVault](https://hashvault.pro) (0% fee, global)

To change pools, edit `config/config.json` or use:
```bash
./scripts/set-wallet.sh --pool pool.supportxmr.com:443 YOUR_WALLET
```

Popular pools:
| Pool | Fee | URL |
|------|-----|-----|
| [HashVault](https://hashvault.pro) | 0% | `pool.hashvault.pro:443` |
| [SupportXMR](https://supportxmr.com) | 0.6% | `pool.supportxmr.com:443` |
| [Nanopool](https://xmr.nanopool.org) | 1% | `xmr-us-east1.nanopool.org:14433` |
| [XMRPool EU](https://xmrpool.eu) | 0.5% | `xmrpool.eu:443` |

## Expected Hashrates

| CPU | Approx. Hashrate |
|-----|-------------------|
| Ryzen 9 5950X | ~16,000 H/s |
| Ryzen 7 5800X | ~9,500 H/s |
| Ryzen 5 5600X | ~7,500 H/s |
| Intel i9-12900K | ~10,000 H/s |
| Intel i7-12700K | ~7,000 H/s |
| Intel i5-12400 | ~5,000 H/s |
| Raspberry Pi 4 | ~150 H/s |

## Directory Structure

```
xmr-cpu-miner/
├── config/
│   ├── config.json            # Balanced profile (default)
│   ├── config-low-power.json  # Low-power profile
│   └── config-max-perf.json   # Max performance profile
├── scripts/
│   ├── install.sh             # Installation script
│   ├── start.sh               # Start miner
│   ├── stop.sh                # Stop miner
│   ├── monitor.sh             # Monitoring dashboard
│   ├── set-wallet.sh          # Set wallet address
│   └── benchmark.sh           # CPU benchmark
├── logs/                      # Mining logs (auto-created)
└── README.md
```

## Requirements

- **OS**: Linux (Ubuntu/Debian, Fedora/CentOS, Arch) or macOS
- **CPU**: Any x86_64 or ARM64 processor
- **RAM**: 2GB+ free (RandomX uses ~2GB for dataset)
- **Network**: Stable internet connection

## Supported Platforms

- Ubuntu / Debian
- Fedora / CentOS / RHEL
- Arch Linux
- macOS (Intel & Apple Silicon)
- Raspberry Pi (ARM64)

## License

MIT — use however you want. XMRig itself is licensed under GPLv3.
