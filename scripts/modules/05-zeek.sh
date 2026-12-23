#!/usr/bin/env bash
# ==============================================================================
# Module 05: Zeek NSM / NIDS (JSON + Community ID) - Ubuntu 24.04 Noble Numbat
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

install_zeek() {
  log_section "Module 05: Installing Zeek Network Security Monitor (Ubuntu 24.04)"

  export DEBIAN_FRONTEND=noninteractive
  local iface
  iface="$(detect_primary_iface "${NIDS_INTERFACE:-auto}")"
  export NIDS_INTERFACE="${iface}"

  log_info "Registering official Zeek OpenSUSE Build Service repo for xUbuntu_24.04..."
  local zeek_repo_url="https://download.opensuse.org/repositories/security:/zeek/xUbuntu_24.04"
  install_apt_keyring \
    "${zeek_repo_url}/Release.key" \
    "/etc/apt/keyrings/security_zeek.gpg"

  echo "deb [signed-by=/etc/apt/keyrings/security_zeek.gpg] ${zeek_repo_url}/ /" \
    > /etc/apt/sources.list.d/security:zeek.list

  apt-get update -y
  apt-get install -y zeek

  # Add Zeek to system PATH
  if [[ ! -f /etc/profile.d/zeek.sh ]]; then
    echo 'export PATH="/opt/zeek/bin:$PATH"' > /etc/profile.d/zeek.sh
  fi
  export PATH="/opt/zeek/bin:$PATH"

  log_info "Configuring Zeek node.cfg for interface ${iface}..."
  cat > /opt/zeek/etc/node.cfg <<EOF
[zeek]
type=standalone
host=localhost
interface=${iface}
EOF

  # Enable JSON logs & Community ID correlation
  if [[ "${ZEEK_JSON_LOGS:-true}" == "true" ]]; then
    cp "${ROOT_DIR}/configs/zeek/local-soc.zeek" /opt/zeek/share/zeek/site/local-soc.zeek
    if ! grep -q "local-soc.zeek" /opt/zeek/share/zeek/site/local.zeek; then
      echo "@load local-soc.zeek" >> /opt/zeek/share/zeek/site/local.zeek
    fi
  fi

  log_info "Deploying Zeek configuration via zeekctl..."
  /opt/zeek/bin/zeekctl deploy

  # Create systemd unit so Zeek survives reboots
  cat > /etc/systemd/system/zeek.service <<'EOF'
[Unit]
Description=Zeek Network Security Monitor
After=network.target suricata-nic-tune.service

[Service]
Type=forking
ExecStart=/opt/zeek/bin/zeekctl start
ExecStop=/opt/zeek/bin/zeekctl stop
ExecReload=/opt/zeek/bin/zeekctl deploy
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

  systemctl daemon-reload
  systemctl enable zeek.service

  # Add zeekctl cron watchdog
  cat > /etc/cron.d/zeek-watchdog <<'EOF'
*/5 * * * * root /opt/zeek/bin/zeekctl cron >/dev/null 2>&1
EOF

  log_ok "Zeek NSM deployed on interface ${iface} (logs: ${ZEEK_LOG_DIR:-/opt/zeek/logs/current})."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  install_zeek
fi
