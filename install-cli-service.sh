#!/bin/bash
set -euo pipefail

# AntGain CLI systemd / launchd service installer
#   curl --connect-timeout 15 --max-time 60 -fsSL https://install.antgain.app/install-cli-service.sh | sudo bash -s YOUR_API_KEY
#   curl ... | sudo env ANTGAIN_API_KEY=YOUR_API_KEY bash
#
# Env: ANTGAIN_SKIP_CONFIRM=1, ANTGAIN_SKIP_START=1 (install unit only),
#      ANTGAIN_AUTO_START=false (install without start), ANTGAIN_INSTALLER_DIR

_ag_installer_root="${ANTGAIN_INSTALLER_DIR:-}"
if [ -z "$_ag_installer_root" ]; then
  _ag_installer_root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
fi

if [ -n "$_ag_installer_root" ] && [ -f "${_ag_installer_root}/lib/common.sh" ]; then
  # shellcheck disable=SC1091
  . "${_ag_installer_root}/lib/common.sh"
else
  _ag_common_tmp="$(mktemp)"
  if ! curl --connect-timeout 15 --max-time 60 -fsSL "${ANTGAIN_INSTALL_BASE:-https://install.antgain.app}/lib/common.sh" -o "$_ag_common_tmp"; then
    echo "Failed to load installer library" >&2
    exit 1
  fi
  # shellcheck disable=SC1090
  . "$_ag_common_tmp"
  rm -f "$_ag_common_tmp"
fi

if [ "${ANTGAIN_FROM_INSTALLER:-}" != "1" ]; then
  ag_log "AntGain CLI Service Installer"
  ag_log "================================"
fi

ag_need_root

if [ -z "$(ag_antgain_bin)" ]; then
  ag_print_error "antgain is not installed"
  ag_log "Install CLI first:"
  ag_log "  curl --connect-timeout 15 --max-time 60 -fsSL ${ANTGAIN_INSTALL_BASE}/install-cli.sh | bash"
  exit 1
fi

if [ "${ANTGAIN_FROM_INSTALLER:-}" != "1" ]; then
  ag_print_success "Found antgain at: $(ag_antgain_bin)"
  ag_verify_cli_binary || exit 1
fi

# API key: private handoff file > arg > env > prompt
if [ -n "${ANTGAIN_API_KEY_FILE:-}" ]; then
  ANTGAIN_API_KEY="$(cat "$ANTGAIN_API_KEY_FILE")"
fi
if [ -n "${ANTGAIN_API_KEY_FILE:-}" ]; then
  :
elif [ -n "${1:-}" ]; then
  ANTGAIN_API_KEY="$1"
elif [ -z "${ANTGAIN_API_KEY:-}" ]; then
  if ag_is_tty; then
    ag_log ""
    read -r -p "Enter your API Key: " ANTGAIN_API_KEY </dev/tty
  else
    ag_print_error "API key required: curl ... | sudo bash -s -- YOUR_API_KEY"
    exit 1
  fi
fi

if [ -z "${ANTGAIN_API_KEY:-}" ]; then
  ag_print_error "API key is required"
  exit 1
fi

if ag_is_version_string "$ANTGAIN_API_KEY"; then
  ag_print_error "Argument looks like a version ($ANTGAIN_API_KEY), not an API key."
  ag_log "Use: curl --connect-timeout 15 --max-time 60 -fsSL ${ANTGAIN_INSTALL_BASE}/install-cli.sh | bash -s -- VERSION YOUR_API_KEY"
  exit 1
fi
if [ "${#ANTGAIN_API_KEY}" -lt 32 ]; then
  ag_print_warning "API key is shorter than expected (${#ANTGAIN_API_KEY} chars) — please verify"
fi

skip_confirm="false"
if [ "${ANTGAIN_SKIP_CONFIRM:-}" = "1" ] || ! ag_is_tty; then
  skip_confirm="true"
fi

if ! ag_should_install_service; then
  ag_print_info "Skipped service install (ANTGAIN_SKIP_START)."
  exit 0
fi

if ! ag_should_start_service; then
  ag_print_info "Installing service unit without starting (ANTGAIN_AUTO_START=false)..."
fi

if ! ag_install_and_start_service "$ANTGAIN_API_KEY" "$skip_confirm"; then
  ag_print_warning "Service setup did not complete."
  ag_print_linux_manual_start_hints
  exit 1
fi

if ag_should_start_service; then
  ag_log ""
  if [ "${ANTGAIN_FROM_INSTALLER:-}" = "1" ]; then
    ag_print_info "[3/3] Checking node connection status..."
  else
    ag_print_info "Checking node connection status..."
  fi
  ag_wait_and_print_node_status "${ANTGAIN_LINUX_START_SCRIPT:-/usr/local/sbin/antgain-service}"
else
  ag_print_service_status
fi

boot_label="enabled"
ag_should_enable_on_boot || boot_label="disabled (ANTGAIN_NO_BOOT=1)"
ag_log ""
ag_print_success "Installation complete (auto-start on boot: ${boot_label})"
ag_log "Useful commands:"
case "$(uname -s)" in
  Darwin*)
    ag_log "  Status:     sudo antgain status"
    ag_log "  Logs:       tail -f /var/log/antgain.log"
    ag_log "  Stop:       sudo antgain stop"
    ag_log "  Service:    sudo launchctl print system/${ANTGAIN_SERVICE_NAME}"
    ;;
  *)
    if ag_has_systemd; then
      ag_log "  Status:     sudo antgain status"
      ag_log "  Logs:       sudo journalctl -u antgain -f"
      ag_log "  Restart:    sudo systemctl restart antgain"
    else
      ag_log "  Status:     sudo ${ANTGAIN_LINUX_START_SCRIPT:-/usr/local/sbin/antgain-service} status"
      ag_log "  Logs:       sudo ${ANTGAIN_LINUX_START_SCRIPT:-/usr/local/sbin/antgain-service} logs -f"
      ag_log "  Stop:       sudo ${ANTGAIN_LINUX_START_SCRIPT:-/usr/local/sbin/antgain-service} stop"
    fi
    ;;
esac
ag_log "  Uninstall:  curl --connect-timeout 15 --max-time 60 -fsSL ${ANTGAIN_INSTALL_BASE}/uninstall-cli.sh | sudo bash"
ag_log "Dashboard: https://antgain.app/dashboard"
