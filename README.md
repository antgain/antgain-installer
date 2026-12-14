# AntGain

AntGain lets you share unused network bandwidth from your computer or server and earn rewards. Install the node, sign in with your API key, and run it in the background.

**Get your API key:** [antgain.app → Settings](https://antgain.app/dashboard/settings)

---

## Quick Install

### Docker (Linux, macOS, Raspberry Pi, NAS)

```bash
curl -fsSL https://install.antgain.app/install-docker.sh | ANTGAIN_API_KEY='PASTE_YOUR_API_KEY_HERE' bash
```

> Add `--install-docker` on Linux if Docker Engine is not installed yet:
> `curl -fsSL https://install.antgain.app/install-docker.sh | ANTGAIN_API_KEY='PASTE_YOUR_API_KEY_HERE' bash -s -- --install-docker`

### Linux & macOS CLI (auto-configures background service)

```bash
curl -fsSL https://install.antgain.app/install-cli.sh | ANTGAIN_API_KEY='PASTE_YOUR_API_KEY_HERE' bash
```

### Windows (PowerShell)

```powershell
$env:ANTGAIN_API_KEY = "PASTE_YOUR_API_KEY_HERE"
irm https://install.antgain.app/install.ps1 | iex
Remove-Item Env:ANTGAIN_API_KEY
```

---

## Guides

| Topic | Document |
|-------|----------|
| Run in **Docker** (one-line installer, `docker run`, Compose, updates) | [docs/docker.md](docs/docker.md) |
| Install on **Linux** (PC, VPS, server) | [docs/linux.md](docs/linux.md) |
| Install on **Linux ARM** (RK3528, armhf, etc.) | [docs/linux-arm.md](docs/linux-arm.md) |
| Install on **macOS** | [docs/macos.md](docs/macos.md) |
| Install on **Windows** (PowerShell) | [docs/windows.md](docs/windows.md) |
| **CLI commands** (all platforms) | [docs/commands.md](docs/commands.md) |

**Docker image:** [Docker Hub — pinors/antgain-cli](https://hub.docker.com/r/pinors/antgain-cli)

---

## What you need

- An AntGain account and API key
- A supported system (see the platform guides above)
- For Docker: keep the `antgain-data` volume when recreating the container; the device ID is generated automatically (see [docs/docker.md](docs/docker.md))

---

## License

MIT
