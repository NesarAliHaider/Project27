#!/usr/bin/env bash
# ==============================================================================
# Purple Loop SOC Stack - Service Control CLI (start|stop|restart|status)
# ==============================================================================

set -euo pipefail

ACTION="${1:-status}"

SERVICES=(
  wazuh-indexer
  wazuh-manager
  wazuh-dashboard
  elasticsearch
  kibana
  filebeat
  Splunkd
  suricata
  zeek
  auditd
  falco-modern-bpf
  purple-loop-opensuite
)

usage() {
  echo "Usage: sudo $0 {start|stop|restart|status}"
  exit 1
}

case "${ACTION}" in
  start|stop|restart)
    for svc in "${SERVICES[@]}"; do
      if systemctl list-unit-files "${svc}.service" &>/dev/null || systemctl status "${svc}" &>/dev/null; then
        echo "[*] ${ACTION^} ${svc}..."
        systemctl "${ACTION}" "${svc}" || true
      fi
    done
    ;;
  status)
    printf "%-28s %-15s %-15s\n" "SERVICE" "INSTALLED" "STATE"
    printf "%-28s %-15s %-15s\n" "----------------------------" "---------------" "---------------"
    for svc in "${SERVICES[@]}"; do
      if systemctl list-unit-files "${svc}.service" 2>/dev/null | grep -q "${svc}"; then
        state="$(systemctl is-active "${svc}" 2>/dev/null || true)"
        printf "%-28s %-15s %-15s\n" "${svc}" "yes" "${state}"
      else
        printf "%-28s %-15s %-15s\n" "${svc}" "no" "-"
      fi
    done
    ;;
  *)
    usage
    ;;
esac
