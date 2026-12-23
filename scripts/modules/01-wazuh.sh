#!/usr/bin/env bash
# ==============================================================================
# Module 01: Wazuh SIEM + HIDS (Indexer, Manager, Dashboard) - Ubuntu 24.04
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

install_wazuh() {
  log_section "Module 01: Installing Wazuh ${WAZUH_VERSION:-4.9} (SIEM + HIDS)"

  if systemctl is-active --quiet wazuh-manager && systemctl is-active --quiet wazuh-dashboard; then
    log_ok "Wazuh Manager & Dashboard are already running. Skipping base installation."
    return 0
  fi

  local work_dir="/opt/purple-loop/tmp/wazuh"
  mkdir -p "${work_dir}"
  cd "${work_dir}"

  log_info "Downloading official Wazuh ${WAZUH_VERSION:-4.9} installation assistant..."
  curl -sO "${WAZUH_INSTALLER_URL:-https://packages.wazuh.com/4.9/wazuh-install.sh}"
  chmod +x wazuh-install.sh

  log_info "Adding Wazuh APT repository with Ubuntu 24.04 signed-by keyring..."
  install_apt_keyring \
    "https://packages.wazuh.com/key/GPG-KEY-WAZUH" \
    "/usr/share/keyrings/wazuh.gpg"
  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
    > /etc/apt/sources.list.d/wazuh.list

  log_info "Running unattended all-in-one Wazuh installation (Indexer + Server + Dashboard)..."
  bash ./wazuh-install.sh -a -i

  # Extract generated credentials from wazuh-install-files.tar if present
  if [[ -f "${work_dir}/wazuh-install-files.tar" ]]; then
    tar -O -xvf "${work_dir}/wazuh-install-files.tar" wazuh-install-files/wazuh-passwords.txt \
      > /root/wazuh-passwords.txt 2>/dev/null || true
    chmod 600 /root/wazuh-passwords.txt 2>/dev/null || true
  fi

  # Optional custom dashboard port override if configured != 443
  if [[ "${WAZUH_DASHBOARD_PORT:-443}" != "443" ]] && [[ -f /etc/wazuh-dashboard/opensearch_dashboards.yml ]]; then
    sed -i "s|^server.port:.*|server.port: ${WAZUH_DASHBOARD_PORT}|" /etc/wazuh-dashboard/opensearch_dashboards.yml
    systemctl restart wazuh-dashboard
  fi

  # Open UFW firewall ports for Wazuh
  ufw_allow_port "${WAZUH_DASHBOARD_PORT:-443}" tcp "Wazuh Dashboard"
  ufw_allow_port "${WAZUH_AGENT_PORT:-1514}" tcp "Wazuh Agent Events"
  ufw_allow_port "${WAZUH_ENROLL_PORT:-1515}" tcp "Wazuh Agent Enrollment"
  ufw_allow_port "${WAZUH_MANAGER_API_PORT:-55000}" tcp "Wazuh API"

  systemctl enable wazuh-indexer wazuh-manager wazuh-dashboard

  log_ok "Wazuh installation complete. Dashboard on port ${WAZUH_DASHBOARD_PORT:-443}."
  log_info "Wazuh generated passwords (if any) saved to /root/wazuh-passwords.txt"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  install_wazuh
fi
