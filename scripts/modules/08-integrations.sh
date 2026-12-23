#!/usr/bin/env bash
# ==============================================================================
# Module 08: SOC Log Pipeline Integrations (NIDS + HIDS -> Wazuh / Elastic / Splunk)
# Target OS: Ubuntu 24.04 Noble Numbat
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

integrate_wazuh() {
  local ossec_conf="/var/ossec/etc/ossec.conf"
  if [[ ! -f "${ossec_conf}" ]]; then
    return 0
  fi

  log_info "Integrating Suricata (eve.json) & Zeek JSON logs into Wazuh Manager..."
  if ! grep -q "/var/log/suricata/eve.json" "${ossec_conf}"; then
    local snippet
    snippet="$(mktemp)"
    render_template "${ROOT_DIR}/configs/wazuh/localfile-nids.xml.tpl" "${snippet}"
    # Insert snippet cleanly right before the closing </ossec_config> tag
    python3 - "${ossec_conf}" "${snippet}" <<'PYEOF'
import sys
conf_path, snip_path = sys.argv[1], sys.argv[2]
with open(conf_path, "r", encoding="utf-8") as f:
    conf = f.read()
with open(snip_path, "r", encoding="utf-8") as f:
    snip = f.read()
idx = conf.rfind("</ossec_config>")
if idx != -1:
    updated = conf[:idx] + "\n" + snip + "\n" + conf[idx:]
    with open(conf_path, "w", encoding="utf-8") as f:
        f.write(updated)
PYEOF
    rm -f "${snippet}"
    systemctl restart wazuh-manager || true
    log_ok "Wazuh Manager integrated with Suricata & Zeek logs."
  else
    log_ok "Wazuh Manager already configured for Suricata/Zeek."
  fi
}

integrate_elastic() {
  if [[ ! -d /etc/filebeat ]]; then
    return 0
  fi

  log_info "Configuring Filebeat pipeline -> Elasticsearch (${ELASTICSEARCH_PORT:-9201})..."
  cp -n /etc/filebeat/filebeat.yml /etc/filebeat/filebeat.yml.bak 2>/dev/null || true
  render_template "${ROOT_DIR}/configs/filebeat/filebeat.yml.tpl" /etc/filebeat/filebeat.yml
  chmod 600 /etc/filebeat/filebeat.yml

  filebeat test config >/dev/null 2>&1 || log_warn "Filebeat config test returned warnings (check ES TLS/creds)."
  systemctl enable --now filebeat
  systemctl restart filebeat || true
  log_ok "Filebeat configured to forward Suricata, Zeek, Auditd, and Falco logs to Elastic."
}

integrate_splunk() {
  local splunk_home="/opt/splunk"
  if [[ ! -d "${splunk_home}/etc/system/local" ]]; then
    return 0
  fi

  log_info "Configuring Splunk inputs.conf & props.conf for Suricata, Zeek, Auditd & Falco..."
  render_template "${ROOT_DIR}/configs/splunk/inputs.conf.tpl" "${splunk_home}/etc/system/local/inputs.conf"
  cp "${ROOT_DIR}/configs/splunk/props.conf.tpl" "${splunk_home}/etc/system/local/props.conf"

  systemctl restart Splunkd || true
  log_ok "Splunk configured to ingest Suricata, Zeek, Auditd, and Falco telemetry."
}

run_integrations() {
  log_section "Module 08: Wiring NIDS & HIDS Telemetry Pipelines into SIEMs"
  integrate_wazuh
  integrate_elastic
  integrate_splunk
  log_ok "All detected SIEM integrations applied."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  run_integrations
fi
