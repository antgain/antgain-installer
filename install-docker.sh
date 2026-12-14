#!/usr/bin/env bash
set -euo pipefail

# AntGain Docker Node One-Line Installer
# Usage:
#   curl -fsSL https://install.antgain.app/install-docker.sh | ANTGAIN_API_KEY='YOUR_API_KEY' bash
#   curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- --api-key YOUR_API_KEY
#   curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- YOUR_API_KEY
#   curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- --uninstall

# Legacy `curl ... | bash -s VALUE` without `--` places the first argument in $0.
case "${0:-}" in
  bash|/bin/bash|dash|/bin/dash|sh|/bin/sh|zsh|ksh|""|*.sh|/*) ;;
  *) set -- "$0" "$@" ;;
esac

INSTALLER_VERSION="1.1.6"
DEFAULT_IMAGE_REPO="${ANTGAIN_IMAGE_REPO:-pinors/antgain-cli}"
IMAGE="${ANTGAIN_IMAGE:-}"
TARGET_VERSION="${ANTGAIN_VERSION:-${VERSION:-}}"
CONTAINER_NAME="${ANTGAIN_CONTAINER_NAME:-antgain-node}"
VOLUME_NAME="${ANTGAIN_VOLUME:-antgain-data}"
API_KEY="${ANTGAIN_API_KEY:-}"
DEVICE_ID="${ANTGAIN_DEVICE_ID:-}"
TRANSPORT="${ANTGAIN_TRANSPORT:-}"
AUTO_INSTALL_DOCKER="${ANTGAIN_INSTALL_DOCKER:-0}"
ASSUME_YES="${ANTGAIN_YES:-0}"
DO_UNINSTALL=0
DO_PURGE=0
WAIT_SECS="${ANTGAIN_START_WAIT_SECS:-15}"

if [ -t 1 ]; then
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  BLUE='\033[0;34m'
  NC='\033[0m'
else
  RED=''
  GREEN=''
  YELLOW=''
  BLUE=''
  NC=''
fi

info()    { printf "%b\n" "${BLUE}ℹ${NC}  $*"; }
success() { printf "%b\n" "${GREEN}✅${NC} $*"; }
warn()    { printf "%b\n" "${YELLOW}⚠️${NC}  $*"; }
error()   { printf "%b\n" "${RED}❌${NC} $*" >&2; }

show_help() {
  cat << 'EOF'
AntGain Docker Node Installer

Usage:
  curl -fsSL https://install.antgain.app/install-docker.sh | ANTGAIN_API_KEY='YOUR_API_KEY' bash
  curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- --api-key YOUR_API_KEY
  curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- YOUR_API_KEY

Options:
  --api-key KEY         AntGain API key (or set ANTGAIN_API_KEY env var)
  --version VERSION     Pin image version tag (e.g. 1.1.6 -> pinors/antgain-cli:v1.1.6)
  --image IMAGE         Override full Docker image (default: pinors/antgain-cli:latest)
  --name NAME           Container name (default: antgain-node)
  --volume VOLUME       Docker volume or host path for /data/.antgain (default: antgain-data)
  --device-id UUID      Optional fixed device UUID (default: auto-generated and saved in volume)
  --transport MODE      Optional transport mode: auto (default) or tcp (for UDP-blocked networks)
  --install-docker      Automatically install Docker Engine on Linux if missing
  -y, --yes             Non-interactive mode (accept defaults)
  --uninstall           Stop and remove the AntGain Docker container
  --purge               With --uninstall, also delete the persistent data volume
  -h, --help            Show this help message
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --api-key)
      [ $# -ge 2 ] || { error "Missing value for --api-key"; exit 1; }
      API_KEY="$2"
      shift 2
      ;;
    --api-key=*)
      API_KEY="${1#*=}"
      shift
      ;;
    --version)
      [ $# -ge 2 ] || { error "Missing value for --version"; exit 1; }
      TARGET_VERSION="$2"
      shift 2
      ;;
    --version=*)
      TARGET_VERSION="${1#*=}"
      shift
      ;;
    --image)
      [ $# -ge 2 ] || { error "Missing value for --image"; exit 1; }
      IMAGE="$2"
      shift 2
      ;;
    --image=*)
      IMAGE="${1#*=}"
      shift
      ;;
    --name)
      [ $# -ge 2 ] || { error "Missing value for --name"; exit 1; }
      CONTAINER_NAME="$2"
      shift 2
      ;;
    --name=*)
      CONTAINER_NAME="${1#*=}"
      shift
      ;;
    --volume)
      [ $# -ge 2 ] || { error "Missing value for --volume"; exit 1; }
      VOLUME_NAME="$2"
      shift 2
      ;;
    --volume=*)
      VOLUME_NAME="${1#*=}"
      shift
      ;;
    --device-id)
      [ $# -ge 2 ] || { error "Missing value for --device-id"; exit 1; }
      DEVICE_ID="$2"
      shift 2
      ;;
    --device-id=*)
      DEVICE_ID="${1#*=}"
      shift
      ;;
    --transport)
      [ $# -ge 2 ] || { error "Missing value for --transport"; exit 1; }
      TRANSPORT="$2"
      shift 2
      ;;
    --transport=*)
      TRANSPORT="${1#*=}"
      shift
      ;;
    --install-docker)
      AUTO_INSTALL_DOCKER=1
      shift
      ;;
    -y|--yes)
      ASSUME_YES=1
      shift
      ;;
    --uninstall)
      DO_UNINSTALL=1
      shift
      ;;
    --purge)
      DO_PURGE=1
      shift
      ;;
    -h|--help)
      show_help
      exit 0
      ;;
    -*)
      error "Unknown option: $1"
      echo "Run with --help for usage." >&2
      exit 1
      ;;
    *)
      if [ -z "$API_KEY" ]; then
        API_KEY="$1"
      else
        error "Unexpected argument: $1"
        exit 1
      fi
      shift
      ;;
  esac
done

TARGET_VERSION="${TARGET_VERSION#v}"
TARGET_VERSION="${TARGET_VERSION#V}"

run_as_root() {
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    error "Root privileges or sudo are required to run: $*"
    exit 1
  fi
}

confirm_tty() {
  local prompt="$1"
  if [ "$ASSUME_YES" = "1" ]; then
    return 0
  fi
  if [ -r /dev/tty ]; then
    local reply=""
    printf "%s [y/N]: " "$prompt" >/dev/tty
    read -r reply </dev/tty || reply=""
    [[ "$reply" =~ ^[Yy]$ ]]
  else
    return 1
  fi
}

install_docker_linux() {
  info "Installing Docker Engine via https://get.docker.com ..."
  if ! command -v curl >/dev/null 2>&1; then
    error "curl is required to install Docker automatically."
    exit 1
  fi
  curl -fsSL https://get.docker.com | run_as_root sh
  if command -v systemctl >/dev/null 2>&1; then
    run_as_root systemctl enable --now docker >/dev/null 2>&1 || true
  elif command -v service >/dev/null 2>&1; then
    run_as_root service docker start >/dev/null 2>&1 || true
  fi
  success "Docker Engine installed."
}

DOCKER_CMD=()
resolve_docker() {
  if ! command -v docker >/dev/null 2>&1; then
    local os_name
    os_name="$(uname -s)"
    if [ "$os_name" = "Linux" ]; then
      if [ "$AUTO_INSTALL_DOCKER" = "1" ] || confirm_tty "Docker is not installed. Install Docker Engine now?"; then
        install_docker_linux
      else
        error "Docker is not installed."
        echo "Install Docker first, or re-run with --install-docker:" >&2
        echo "  curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- --install-docker --api-key YOUR_API_KEY" >&2
        exit 1
      fi
    else
      error "Docker is not installed."
      echo "Install Docker Desktop from https://docs.docker.com/get-docker/ and re-run this script." >&2
      exit 1
    fi
  fi

  if docker info >/dev/null 2>&1; then
    DOCKER_CMD=(docker)
    return 0
  fi

  if [ "${EUID:-$(id -u)}" -ne 0 ] && command -v sudo >/dev/null 2>&1 && sudo docker info >/dev/null 2>&1; then
    DOCKER_CMD=(sudo docker)
    return 0
  fi

  if [ "$(uname -s)" = "Linux" ] && command -v systemctl >/dev/null 2>&1; then
    warn "Docker daemon is not running; attempting to start docker.service..."
    run_as_root systemctl start docker >/dev/null 2>&1 || true
    sleep 2
    if docker info >/dev/null 2>&1; then
      DOCKER_CMD=(docker)
      return 0
    elif [ "${EUID:-$(id -u)}" -ne 0 ] && command -v sudo >/dev/null 2>&1 && sudo docker info >/dev/null 2>&1; then
      DOCKER_CMD=(sudo docker)
      return 0
    fi
  fi

  error "Cannot connect to the Docker daemon. Make sure Docker is running and try again."
  exit 1
}

docker_run_cmd() {
  "${DOCKER_CMD[@]}" "$@"
}

echo "🚀 AntGain Docker Node Installer v${INSTALLER_VERSION}"
echo "=============================================="

resolve_docker

if [ "$DO_UNINSTALL" = "1" ]; then
  if docker_run_cmd ps -a --format '{{.Names}}' | grep -Fxq "$CONTAINER_NAME"; then
    info "Stopping and removing container '${CONTAINER_NAME}'..."
    docker_run_cmd rm -f "$CONTAINER_NAME" >/dev/null
    success "Removed container '${CONTAINER_NAME}'."
  else
    warn "Container '${CONTAINER_NAME}' was not found."
  fi

  if [ "$DO_PURGE" = "1" ]; then
    if [[ "$VOLUME_NAME" != /* && "$VOLUME_NAME" != ./* && "$VOLUME_NAME" != ../* ]] \
      && docker_run_cmd volume inspect "$VOLUME_NAME" >/dev/null 2>&1; then
      info "Removing persistent volume '${VOLUME_NAME}'..."
      if docker_run_cmd volume rm "$VOLUME_NAME" >/dev/null 2>&1; then
        success "Removed volume '${VOLUME_NAME}'."
      else
        warn "Volume '${VOLUME_NAME}' is still in use by another container; skipped."
      fi
    else
      warn "Volume '${VOLUME_NAME}' was not removed (not found or host bind path)."
    fi
  else
    info "Persistent data '${VOLUME_NAME}' was kept. Pass --purge to delete it."
  fi
  exit 0
fi

# Resolve Docker image tag
if [ -z "$IMAGE" ]; then
  if [ -n "$TARGET_VERSION" ]; then
    IMAGE="${DEFAULT_IMAGE_REPO}:v${TARGET_VERSION}"
  else
    IMAGE="${DEFAULT_IMAGE_REPO}:latest"
  fi
fi

# Prompt securely for API key if not provided
if [ -z "$API_KEY" ] && [ -r /dev/tty ]; then
  printf "🔑 Enter your AntGain API Key (input hidden): " >/dev/tty
  read -rs API_KEY </dev/tty || API_KEY=""
  printf "\n" >/dev/tty
fi

if [ -z "$API_KEY" ]; then
  error "API Key is required."
  echo "" >&2
  echo "Provide it via ANTGAIN_API_KEY or --api-key:" >&2
  echo "  curl -fsSL https://install.antgain.app/install-docker.sh | ANTGAIN_API_KEY='YOUR_API_KEY' bash" >&2
  echo "  curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- --api-key YOUR_API_KEY" >&2
  echo "Get your API key from: https://antgain.app/dashboard/settings" >&2
  exit 1
fi

if [ "${#API_KEY}" -lt 10 ]; then
  warn "API Key looks unusually short; please double-check it in your dashboard."
fi

if [ -n "$TRANSPORT" ]; then
  case "$TRANSPORT" in
    auto|quic|tcp) ;;
    *)
      error "Invalid transport '${TRANSPORT}'. Expected: auto, quic, or tcp."
      exit 1
      ;;
  esac
fi

info "Image:      ${IMAGE}"
info "Container:  ${CONTAINER_NAME}"
info "Data store: ${VOLUME_NAME} -> /data/.antgain"

# Pull latest image first so downtime during container replacement is minimal
info "Pulling Docker image..."
if ! docker_run_cmd pull "$IMAGE"; then
  error "Failed to pull image '${IMAGE}'."
  exit 1
fi

# Ensure named volume exists (unless user passed a host bind path)
if [[ "$VOLUME_NAME" != /* && "$VOLUME_NAME" != ./* && "$VOLUME_NAME" != ../* ]]; then
  docker_run_cmd volume create "$VOLUME_NAME" >/dev/null
fi

# Pass secrets via a mode-0600 temporary env file rather than process argv
TMP_ENV="$(mktemp)"
cleanup_env() {
  rm -f "$TMP_ENV"
}
trap cleanup_env EXIT INT TERM
chmod 600 "$TMP_ENV"
printf 'ANTGAIN_API_KEY=%s\n' "$API_KEY" >"$TMP_ENV"
if [ -n "$DEVICE_ID" ]; then
  printf 'ANTGAIN_DEVICE_ID=%s\n' "$DEVICE_ID" >>"$TMP_ENV"
fi
if [ -n "$TRANSPORT" ]; then
  printf 'ANTGAIN_TRANSPORT=%s\n' "$TRANSPORT" >>"$TMP_ENV"
fi

# Replace any existing container with the same name while preserving the data volume
if docker_run_cmd ps -a --format '{{.Names}}' | grep -Fxq "$CONTAINER_NAME"; then
  info "Replacing existing container '${CONTAINER_NAME}' (keeping '${VOLUME_NAME}')..."
  docker_run_cmd stop -t 30 "$CONTAINER_NAME" >/dev/null 2>&1 || true
  docker_run_cmd rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
fi

info "Starting AntGain Docker node..."
docker_run_cmd run -d \
  --name "$CONTAINER_NAME" \
  --restart unless-stopped \
  --stop-timeout 30 \
  --init \
  --health-cmd="antgain health || exit 1" \
  --health-interval=30s \
  --health-timeout=5s \
  --health-start-period=120s \
  --health-retries=3 \
  --env-file "$TMP_ENV" \
  -v "${VOLUME_NAME}:/data/.antgain" \
  "$IMAGE" >/dev/null

rm -f "$TMP_ENV"

# Wait up to WAIT_SECS for live connected status
info "Waiting for Gateway connection (up to ${WAIT_SECS}s)..."
CONNECTED=0
EXITED=0
for ((i = 1; i <= WAIT_SECS; i++)); do
  state="$(docker_run_cmd inspect -f '{{.State.Status}}' "$CONTAINER_NAME" 2>/dev/null || echo "unknown")"
  if [ "$state" = "exited" ] || [ "$state" = "dead" ]; then
    EXITED=1
    break
  fi

  if status_json="$(docker_run_cmd exec "$CONTAINER_NAME" antgain status --format json 2>/dev/null)"; then
    if printf '%s' "$status_json" | grep -Eqi '"gateway_link"[[:space:]]*:[[:space:]]*"connected"|"state"[[:space:]]*:[[:space:]]*"connected"'; then
      CONNECTED=1
      break
    fi
  fi
  sleep 1
done

echo ""
if [ "$EXITED" = "1" ]; then
  error "Container '${CONTAINER_NAME}' exited unexpectedly during startup."
  echo "Recent logs:" >&2
  docker_run_cmd logs --tail 30 "$CONTAINER_NAME" >&2 || true
  exit 1
elif [ "$CONNECTED" = "1" ]; then
  success "AntGain Docker node is running and connected!"
else
  warn "Container '${CONTAINER_NAME}' is running and still connecting in the background."
  info "Initial registration or automatic transport fallback may take a few more seconds."
fi

CMD_PREFIX="${DOCKER_CMD[*]}"
echo ""
echo "Useful commands:"
echo "  Check status:  ${CMD_PREFIX} exec ${CONTAINER_NAME} antgain status"
echo "  Health check:  ${CMD_PREFIX} exec ${CONTAINER_NAME} antgain health"
echo "  View logs:     ${CMD_PREFIX} logs -f ${CONTAINER_NAME}"
echo "  Audit logs:    ${CMD_PREFIX} exec ${CONTAINER_NAME} antgain logs -n 50"
echo "  Update image:  curl -fsSL https://install.antgain.app/docker-update.sh | bash -s -- ${CONTAINER_NAME}"
echo "  Uninstall:     curl -fsSL https://install.antgain.app/install-docker.sh | bash -s -- --uninstall"
echo ""
echo "Dashboard: https://antgain.app/dashboard"
