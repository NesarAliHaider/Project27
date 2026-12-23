#!/usr/bin/env bash
# ==============================================================================
# Purple Loop SOC Stack - Comprehensive Healthcheck
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

ENV_FILE="${ROOT_DIR}/config/soc.env"
if [[ -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a
fi

check_port() {
  local name="$1"
  local port="$2"
  if ss -tuln | grep -qE ":${port}\b"; then
    log_ok "${name} listening on port ${port}"
  else
    log_warn "${name} NOT listening on port ${port}"
  fi
}

check_service() {
  local svc="$1"
  if systemctl list-unit-files "${svc}.service" 2>/dev/null | grep -q "${svc}"; then
    if systemctl is-active --quiet "${svc}"; then
      log_ok "Service ${svc}: active"
    else
      log_error "Service ${svc}: NOT active"
    fi
  fi
}

main() {
  log_section "Purple Loop SOC Healthcheck"

  for svc in wazuh-indexer wazuh-manager wazuh-dashboard elasticsearch kibana filebeat Splunkd suricata zeek auditd falco-modern-bpf; do
    check_service "${svc}"
  done

  echo ""
  check_port "Wazuh Dashboard" "${WAZUH_DASHBOARD_PORT:-443}"
  check_port "Wazuh Agent Port" "${WAZUH_AGENT_PORT:-1514}"
  check_port "Elasticsearch" "${ELASTICSEARCH_PORT:-9201}"
  check_port "Kibana / Elastic Security" "${KIBANA_PORT:-5601}"
  check_port "Splunk Web" "${SPLUNK_WEB_PORT:-8000}"
  check_port "OpenSuite OpenSearch" "${OPENSEARCH_PORT:-9202}"
  check_port "OpenSuite TheHive 5" "${THEHIVE_PORT:-9000}"
  check_port "OpenSuite Cortex" "${CORTEX_PORT:-9001}"
  check_port "OpenSuite Shuffle SOAR" "${SHUFFLE_HTTP_PORT:-3001}"
  check_port "OpenSuite CyberChef" "${CYBERCHEF_PORT:-8085}"

  echo ""
  if [[ -f "${SURICATA_LOG_DIR:-/var/log/suricata}/eve.json" ]]; then
    log_ok "Suricata eve.json exists ($(wc -l < "${SURICATA_LOG_DIR:-/var/log/suricata}/eve.json") events logged)"
  else
    log_warn "Suricata eve.json not found yet."
  fi

  if [[ -d "${ZEEK_LOG_DIR:-/opt/zeek/logs/current}" ]]; then
    log_ok "Zeek log directory present (${ZEEK_LOG_DIR:-/opt/zeek/logs/current})"
  else
    log_warn "Zeek current log directory not found yet."
  fi

  if command -v docker &>/dev/null && [[ -f "${OPENSUITE_DIR:-/opt/purple-loop/opensuite}/docker-compose.yml" ]]; then
    echo ""
    log_info "OpenSuite Container Status:"
    docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | grep -E "NAMES|soc-" || true
  fi
}

main "$@"
