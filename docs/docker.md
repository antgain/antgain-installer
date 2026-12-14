# AntGain Node for Docker

Run AntGain in Docker on Linux, macOS, Raspberry Pi, or NAS (`amd64`, `arm64`, `armv7`).

## 1. Quick install (Recommended)

1. Copy your **API Key** from [Account Settings](https://antgain.app/dashboard/settings).
2. Replace `PASTE_YOUR_API_KEY_HERE` and run:

```bash
curl -fsSL https://install.antgain.app/install-docker.sh | ANTGAIN_API_KEY='PASTE_YOUR_API_KEY_HERE' bash
```

The script pulls `pinors/antgain-cli:latest`, mounts a persistent `antgain-data` volume so your device identity stays consistent, and starts `antgain-node` in the background.

On Linux hosts without Docker installed yet, add `--install-docker`:

```bash
curl -fsSL https://install.antgain.app/install-docker.sh | ANTGAIN_API_KEY='PASTE_YOUR_API_KEY_HERE' bash -s -- --install-docker
```

## 2. Check your node

```bash
docker exec antgain-node antgain status
docker exec antgain-node antgain health
docker logs --tail 50 antgain-node
```

Open your [Dashboard](https://antgain.app/dashboard) to view connected devices, usage, and earnings.

## Everyday commands

```bash
# Follow logs (Ctrl+C to exit)
docker logs -f antgain-node

# Stop, start, or restart
docker stop antgain-node
docker start antgain-node
docker restart antgain-node

# Upgrade the image (keeps your antgain-data volume)
curl -fsSL https://install.antgain.app/docker-update.sh | bash -s -- antgain-node

# Uninstall (add --purge to also delete the data volume)
curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- --uninstall
```

## Manual setup (`docker run` / Compose)

Store your key in a private `.env` file (`chmod 600 antgain.env`):

```bash
printf 'ANTGAIN_API_KEY=PASTE_YOUR_API_KEY_HERE\n' > antgain.env
chmod 600 antgain.env
```

Start with `docker run`:

```bash
docker run -d \
  --name antgain-node \
  --restart unless-stopped \
  --stop-timeout 30 \
  --health-cmd="antgain health || exit 1" \
  --health-interval=30s \
  --health-timeout=5s \
  --health-start-period=120s \
  --health-retries=3 \
  --env-file ./antgain.env \
  -v antgain-data:/data/.antgain \
  pinors/antgain-cli:latest
```

Or save `compose.yaml` in the same folder and run `docker compose up -d`:

```yaml
services:
  antgain-node:
    image: pinors/antgain-cli:latest
    container_name: antgain-node
    restart: unless-stopped
    stop_grace_period: 30s
    healthcheck:
      test: ["CMD-SHELL", "antgain health || exit 1"]
      interval: 30s
      timeout: 5s
      start_period: 120s
      retries: 3
    env_file:
      - ./antgain.env
    volumes:
      - antgain-data:/data/.antgain

volumes:
  antgain-data:
    name: antgain-data
```

Keep the `antgain-data` volume when recreating or upgrading the container so your device stays linked to the same identity.

## Environment variables

| Variable | Required | Description |
|----------|----------|-------------|
| `ANTGAIN_API_KEY` | Yes | Your API key from Account Settings. |
| `ANTGAIN_DEVICE_ID` | No | Optional fixed UUID. Leave unset to generate and save one automatically. |
| `ANTGAIN_TRANSPORT` | No | Leave unset for automatic connection handling. Set `tcp` only if your firewall permanently blocks UDP. |

## Need help?

If the node cannot connect, verify your internet access and API key, then run `docker exec antgain-node antgain logs -n 50`. On networks that permanently block UDP traffic, set `ANTGAIN_TRANSPORT=tcp` and recreate the container.

Visit the [Help Center](https://antgain.app/help) or [contact support](https://antgain.app/contact). Review any log excerpt before sharing.
