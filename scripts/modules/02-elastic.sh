#!/usr/bin/env bash
# ==============================================================================
# Module 02: Elastic Stack (Elasticsearch + Kibana + Elastic Security + Filebeat)
# Target OS: Ubuntu 24.04 Noble Numbat
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

install_elastic() {
  log_section "Module 02: Installing Elastic Stack & Elastic Security (${ELASTIC_MAJOR_VERSION:-8}.x)"

  export DEBIAN_FRONTEND=noninteractive

  log_info "Registering Elastic ${ELASTIC_MAJOR_VERSION:-8}.x APT repository (Ubuntu 24.04 signed-by)..."
  install_apt_keyring \
    "https://artifacts.elastic.co/GPG-KEY-elasticsearch" \
    "/usr/share/keyrings/elasticsearch-keyring.gpg"

  echo "deb [signed-by=/usr/share/keyrings/elasticsearch-keyring.gpg] https://artifacts.elastic.co/packages/${ELASTIC_MAJOR_VERSION:-8}.x/apt stable main" \
    > /etc/apt/sources.list.d/elastic-8.x.list

  apt-get update -y
  apt-get install -y elasticsearch kibana filebeat

  log_info "Configuring Elasticsearch heap (${ELASTIC_HEAP_SIZE:-4g}) and port (${ELASTICSEARCH_PORT:-9201})..."
  mkdir -p /etc/elasticsearch/jvm.options.d
  cat > /etc/elasticsearch/jvm.options.d/soc-heap.options <<EOF
-Xms${ELASTIC_HEAP_SIZE:-4g}
-Xmx${ELASTIC_HEAP_SIZE:-4g}
EOF

  local es_yml="/etc/elasticsearch/elasticsearch.yml"
  if [[ -f "${es_yml}" ]]; then
    cp -n "${es_yml}" "${es_yml}.bak" || true
    sed -i "s|^#*http.port:.*|http.port: ${ELASTICSEARCH_PORT:-9201}|" "${es_yml}"
    sed -i "s|^#*network.host:.*|network.host: ${SOC_BIND_IP:-0.0.0.0}|" "${es_yml}"
    if ! grep -q "^http.port:" "${es_yml}"; then
      echo "http.port: ${ELASTICSEARCH_PORT:-9201}" >> "${es_yml}"
    fi
    if ! grep -q "^discovery.type:" "${es_yml}"; then
      echo "discovery.type: single-node" >> "${es_yml}"
    fi
  fi

  systemctl daemon-reload
  systemctl enable --now elasticsearch

  log_info "Waiting for Elasticsearch API on port ${ELASTICSEARCH_PORT:-9201}..."
  for _ in $(seq 1 30); do
    if curl -sk "https://127.0.0.1:${ELASTICSEARCH_PORT:-9201}" >/dev/null 2>&1 || \
       curl -s "http://127.0.0.1:${ELASTICSEARCH_PORT:-9201}" >/dev/null 2>&1; then
      break
    fi
    sleep 3
  done

  if [[ -n "${ELASTIC_ADMIN_PASSWORD:-}" ]]; then
    log_info "Setting 'elastic' superuser password..."
    printf '%s\n%s\n' "${ELASTIC_ADMIN_PASSWORD}" "${ELASTIC_ADMIN_PASSWORD}" \
      | /usr/share/elasticsearch/bin/elasticsearch-reset-password -u elastic -i -b >/dev/null 2>&1 || true
  fi

  log_info "Configuring Kibana + Elastic Security on port ${KIBANA_PORT:-5601}..."
  local kib_yml="/etc/kibana/kibana.yml"
  if [[ -f "${kib_yml}" ]]; then
    cp -n "${kib_yml}" "${kib_yml}.bak" || true
    cat > "${kib_yml}" <<EOF
server.port: ${KIBANA_PORT:-5601}
server.host: "${SOC_BIND_IP:-0.0.0.0}"
server.name: "${SOC_HOSTNAME:-soc-core-01}-kibana"
elasticsearch.hosts: ["https://127.0.0.1:${ELASTICSEARCH_PORT:-9201}"]
elasticsearch.ssl.verificationMode: none
xpack.security.enabled: true
xpack.encryptedSavedObjects.encryptionKey: "$(generate_secret 32)"
xpack.reporting.encryptionKey: "$(generate_secret 32)"
xpack.security.encryptionKey: "$(generate_secret 32)"
EOF
  fi

  # Generate enrollment token for Kibana if Elastic 8 auto-configured TLS
  if [[ -x /usr/share/elasticsearch/bin/elasticsearch-create-enrollment-token ]]; then
    /usr/share/elasticsearch/bin/elasticsearch-create-enrollment-token -s kibana \
      > /root/kibana-enrollment-token.txt 2>/dev/null || true
    chmod 600 /root/kibana-enrollment-token.txt 2>/dev/null || true
  fi

  systemctl enable --now kibana

  # Configure Filebeat modules for system + suricata + zeek
  log_info "Enabling Filebeat SOC modules (system, suricata, zeek, auditd)..."
  filebeat modules enable system suricata zeek auditd >/dev/null 2>&1 || true

  ufw_allow_port "${ELASTICSEARCH_PORT:-9201}" tcp "Elasticsearch API"
  ufw_allow_port "${KIBANA_PORT:-5601}" tcp "Kibana & Elastic Security"
  ufw_allow_port "${FLEET_SERVER_PORT:-8220}" tcp "Elastic Fleet Server"

  log_ok "Elastic Stack & Elastic Security installed (Kibana port ${KIBANA_PORT:-5601}, ES port ${ELASTICSEARCH_PORT:-9201})."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  install_elastic
fi
