#!/usr/bin/env bash
# ==============================================================================
# Purple Loop SOC Stack - Safe Uninstall / Teardown Script
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

require_root

FORCE="false"
if [[ "${1:-}" == "--force" ]]; then
  FORCE="true"
fi

if [[ "${FORCE}" != "true" ]]; then
  read -r -p "This will stop and remove installed SOC services and OpenSuite containers. Continue? [y/N]: " ans
  if [[ ! "${ans}" =~ ^[Yy]$ ]]; then
    log_info "Aborted."
    exit 0
  fi
fi

log_section "Teardown Purple Loop SOC Stack"

# Stop OpenSuite containers
if [[ -f /opt/purple-loop/opensuite/docker-compose.yml ]]; then
  docker compose -f /opt/purple-loop/opensuite/docker-compose.yml down -v || true
fi

for svc in purple-loop-opensuite suricata-rules-update.timer suricata-nic-tune suricata zeek Splunkd filebeat kibana elasticsearch wazuh-dashboard wazuh-manager wazuh-indexer falco-modern-bpf; do
  systemctl disable --now "${svc}" 2>/dev/null || true
done

export DEBIAN_FRONTEND=noninteractive
apt-get purge -y wazuh-manager wazuh-indexer wazuh-dashboard elasticsearch kibana filebeat suricata zeek falco 2>/dev/null || true
if dpkg -l | grep -q "^ii\s*splunk"; then
  dpkg --purge splunk || true
fi
apt-get autoremove -y || true

rm -rf /opt/purple-loop/tmp
log_ok "SOC services removed. Configuration backups and /root/purple-loop-soc-credentials.txt were preserved unless deleted manually."
