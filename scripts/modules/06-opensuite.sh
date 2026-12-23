#!/usr/bin/env bash
# ==============================================================================
# Module 06: OpenSuite SOC (OpenSearch, TheHive 5, Cortex, Shuffle SOAR, CyberChef)
# Target OS: Ubuntu 24.04 Noble Numbat
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

install_opensuite() {
  log_section "Module 06: Deploying OpenSuite (OpenSearch + TheHive + Cortex + Shuffle SOAR + CyberChef)"

  local target_dir="${OPENSUITE_DIR:-/opt/purple-loop/opensuite}"
  mkdir -p "${target_dir}"
  cp "${ROOT_DIR}/docker/opensuite/docker-compose.yml" "${target_dir}/docker-compose.yml"

  # Shuffle & Cortex/TheHive data directories with safe permissions
  mkdir -p "${target_dir}/data/shuffle-db" \
           "${target_dir}/data/shuffle-apps" \
           "${target_dir}/data/shuffle-files" \
           "${target_dir}/data/thehive" \
           "${target_dir}/data/cortex" \
           "${target_dir}/data/opensearch"
  chmod -R 775 "${target_dir}/data" || true
  chown -R 1000:1000 "${target_dir}/data/opensearch" "${target_dir}/data/shuffle-db" || true

  cat > "${target_dir}/.env" <<EOF
OPENSEARCH_PORT=${OPENSEARCH_PORT:-9202}
OPENSEARCH_DASHBOARDS_PORT=${OPENSEARCH_DASHBOARDS_PORT:-5602}
OPENSEARCH_ADMIN_PASSWORD=${OPENSEARCH_ADMIN_PASSWORD}
THEHIVE_PORT=${THEHIVE_PORT:-9000}
CORTEX_PORT=${CORTEX_PORT:-9001}
SHUFFLE_HTTP_PORT=${SHUFFLE_HTTP_PORT:-3001}
SHUFFLE_HTTPS_PORT=${SHUFFLE_HTTPS_PORT:-3443}
CYBERCHEF_PORT=${CYBERCHEF_PORT:-8085}
EOF

  log_info "Pulling and starting OpenSuite containers..."
  docker compose -f "${target_dir}/docker-compose.yml" --env-file "${target_dir}/.env" pull
  docker compose -f "${target_dir}/docker-compose.yml" --env-file "${target_dir}/.env" up -d

  # Register systemd wrapper for OpenSuite stack
  cat > /etc/systemd/system/purple-loop-opensuite.service <<EOF
[Unit]
Description=Purple Loop OpenSuite SOC Stack (OpenSearch, TheHive, Cortex, Shuffle, CyberChef)
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=${target_dir}
ExecStart=/usr/bin/docker compose --env-file ${target_dir}/.env up -d
ExecStop=/usr/bin/docker compose --env-file ${target_dir}/.env down

[Install]
WantedBy=multi-user.target
EOF

  systemctl daemon-reload
  systemctl enable purple-loop-opensuite.service

  ufw_allow_port "${OPENSEARCH_PORT:-9202}" tcp "OpenSuite OpenSearch"
  ufw_allow_port "${OPENSEARCH_DASHBOARDS_PORT:-5602}" tcp "OpenSuite OpenSearch Dashboards"
  ufw_allow_port "${THEHIVE_PORT:-9000}" tcp "OpenSuite TheHive 5 IR"
  ufw_allow_port "${CORTEX_PORT:-9001}" tcp "OpenSuite Cortex"
  ufw_allow_port "${SHUFFLE_HTTP_PORT:-3001}" tcp "OpenSuite Shuffle SOAR"
  ufw_allow_port "${SHUFFLE_HTTPS_PORT:-3443}" tcp "OpenSuite Shuffle SOAR HTTPS"
  ufw_allow_port "${CYBERCHEF_PORT:-8085}" tcp "OpenSuite CyberChef"

  log_ok "OpenSuite deployed via Docker Compose at ${target_dir}."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  install_opensuite
fi
