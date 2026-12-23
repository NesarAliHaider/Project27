#!/usr/bin/env bash
# ==============================================================================
# Module 03: Splunk Enterprise SIEM - Ubuntu 24.04 Noble Numbat
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

install_splunk() {
  log_section "Module 03: Installing Splunk Enterprise ${SPLUNK_VERSION:-9.3.2}"

  local splunk_home="/opt/splunk"
  if [[ -x "${splunk_home}/bin/splunk" ]] && systemctl is-active --quiet Splunkd; then
    log_ok "Splunk Enterprise is already installed and running."
    return 0
  fi

  local tmp_dir="/opt/purple-loop/tmp/splunk"
  local deb_file="${tmp_dir}/splunk-${SPLUNK_VERSION:-9.3.2}.deb"
  mkdir -p "${tmp_dir}"

  if [[ ! -f "${deb_file}" ]]; then
    log_info "Downloading Splunk Enterprise .deb package..."
    curl -fL --retry 3 -o "${deb_file}" "${SPLUNK_DEB_URL}"
  fi

  log_info "Installing Splunk .deb package..."
  dpkg -i "${deb_file}"

  log_info "Seeding Splunk admin credentials via user-seed.conf..."
  mkdir -p "${splunk_home}/etc/system/local"
  cat > "${splunk_home}/etc/system/local/user-seed.conf" <<EOF
[user_info]
USERNAME = ${SPLUNK_ADMIN_USER:-admin}
PASSWORD = ${SPLUNK_ADMIN_PASSWORD}
EOF

  # Configure Splunk Web & Management ports
  cat > "${splunk_home}/etc/system/local/web.conf" <<EOF
[settings]
httpport = ${SPLUNK_WEB_PORT:-8000}
enableSplunkWebSSL = false
EOF

  # Enable Splunk indexes for SOC telemetry
  cat > "${splunk_home}/etc/system/local/indexes.conf" <<'EOF'
[soc_nids]
homePath   = $SPLUNK_DB/soc_nids/db
coldPath   = $SPLUNK_DB/soc_nids/colddb
thawedPath = $SPLUNK_DB/soc_nids/thaweddb

[soc_hids]
homePath   = $SPLUNK_DB/soc_hids/db
coldPath   = $SPLUNK_DB/soc_hids/colddb
thawedPath = $SPLUNK_DB/soc_hids/thaweddb
EOF

  log_info "Enabling Splunk systemd boot-start and accepting license..."
  "${splunk_home}/bin/splunk" enable boot-start -systemd-managed 1 \
    --accept-license --answer-yes --no-prompt

  systemctl start Splunkd

  # Enable Universal Forwarder receiving port (9997) & HEC
  "${splunk_home}/bin/splunk" enable listen "${SPLUNK_RECEIVER_PORT:-9997}" \
    -auth "${SPLUNK_ADMIN_USER:-admin}:${SPLUNK_ADMIN_PASSWORD}" || true

  ufw_allow_port "${SPLUNK_WEB_PORT:-8000}" tcp "Splunk Web UI"
  ufw_allow_port "${SPLUNK_MGMT_PORT:-8089}" tcp "Splunk Management API"
  ufw_allow_port "${SPLUNK_HEC_PORT:-8088}" tcp "Splunk HEC"
  ufw_allow_port "${SPLUNK_RECEIVER_PORT:-9997}" tcp "Splunk Forwarder Receiver"

  log_ok "Splunk Enterprise installed and running on http://<host>:${SPLUNK_WEB_PORT:-8000}."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  install_splunk
fi
