#!/bin/bash
set -euo pipefail
# Short alias for install-docker.sh; preserves both local and piped usage.
case "${0:-}" in
  bash|/bin/bash|dash|/bin/dash|sh|/bin/sh|zsh|ksh|""|*.sh|/*) ;;
  *) set -- "$0" "$@" ;;
esac
root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -f "${root}/install-docker.sh" ]; then
  exec bash "${root}/install-docker.sh" "$@"
fi
temporary="$(mktemp)"
trap 'rm -f "$temporary"' EXIT
curl --connect-timeout 15 --max-time 60 -fsSL "${ANTGAIN_INSTALL_BASE:-https://install.antgain.app}/install-docker.sh" -o "$temporary"
bash "$temporary" "$@"
