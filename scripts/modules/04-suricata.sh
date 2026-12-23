#!/usr/bin/env bash
# ==============================================================================
# Module 04: Suricata NIDS / IPS + ET Open Rules - Ubuntu 24.04 Noble Numbat
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

install_suricata() {
  log_section "Module 04: Installing Suricata NIDS + Emerging Threats Rules"

  export DEBIAN_FRONTEND=noninteractive
  local iface
  iface="$(detect_primary_iface "${NIDS_INTERFACE:-auto}")"
  export NIDS_INTERFACE="${iface}"

  log_info "Adding OISF Suricata stable PPA for Ubuntu 24.04 (noble)..."
  add-apt-repository -y ppa:oisf/suricata-stable
  apt-get update -y
  apt-get install -y suricata jq

  # Disable NIC offloading so Suricata sees complete unsegmented frames
  if [[ "${SURICATA_DISABLE_NIC_OFFLOAD:-true}" == "true" ]]; then
    log_info "Configuring systemd NIC offload disable service for ${iface}..."
    cat > /etc/systemd/system/suricata-nic-tune.service <<EOF
[Unit]
Description=Disable NIC Offloading for Suricata/Zeek NIDS (${iface})
After=network.target
Before=suricata.service zeek.service

[Service]
Type=oneshot
ExecStart=/sbin/ethtool -K ${iface} gro off lro off tso off gso off rx off tx off
ExecStart=/sbin/ip link set dev ${iface} promisc on
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable --now suricata-nic-tune.service || true
  fi

  # Apply SOC overlay configuration
  local suri_conf="/etc/suricata/suricata.yaml"
  if [[ -f "${suri_conf}" ]]; then
    cp -n "${suri_conf}" "${suri_conf}.bak" || true
  fi
  render_template "${ROOT_DIR}/configs/suricata/suricata-soc.yaml.tpl" /etc/suricata/suricata-soc.yaml

  # Configure /etc/default/suricata for AF_PACKET on detected interface
  cat > /etc/default/suricata <<EOF
RUN=yes
LISTENMODE=af-packet
IFACE=${iface}
SURCONF=/etc/suricata/suricata.yaml
EOF

  # Include SOC overlay in main suricata.yaml if not already included
  if [[ -f "${suri_conf}" ]] && ! grep -q "suricata-soc.yaml" "${suri_conf}"; then
    printf '\ninclude: /etc/suricata/suricata-soc.yaml\n' >> "${suri_conf}"
  fi

  if [[ "${SURICATA_ENABLE_ET_OPEN:-true}" == "true" ]]; then
    log_info "Updating Suricata Emerging Threats (et/open) ruleset..."
    suricata-update enable-source et/open || true
    suricata-update || log_warn "suricata-update encountered a warning; check internet/rules."
  fi

  log_info "Validating Suricata configuration..."
  suricata -T -c /etc/suricata/suricata.yaml -v || log_warn "Suricata config test returned warnings."

  systemctl enable --now suricata

  # Daily rule refresh systemd timer
  cat > /etc/systemd/system/suricata-rules-update.service <<'EOF'
[Unit]
Description=Update Suricata ET Rules

[Service]
Type=oneshot
ExecStart=/usr/bin/suricata-update
ExecStartPost=/bin/systemctl reload suricata
EOF

  cat > /etc/systemd/system/suricata-rules-update.timer <<'EOF'
[Unit]
Description=Daily Suricata Rule Update Timer

[Timer]
OnCalendar=daily
Persistent=true

[Install]
WantedBy=timers.target
EOF

  systemctl daemon-reload
  systemctl enable --now suricata-rules-update.timer

  log_ok "Suricata NIDS active on interface ${iface} (logs: ${SURICATA_LOG_DIR:-/var/log/suricata}/eve.json)."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  install_suricata
fi
