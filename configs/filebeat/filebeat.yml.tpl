# ==============================================================================
# Filebeat SOC Configuration -> Elasticsearch / Elastic Security
# ==============================================================================

filebeat.inputs:
  - type: filestream
    id: suricata-eve
    enabled: true
    paths:
      - ${SURICATA_LOG_DIR}/eve.json
    parsers:
      - ndjson:
          keys_under_root: true
          add_error_key: true
    fields:
      soc_source: suricata
    fields_under_root: true

  - type: filestream
    id: zeek-json
    enabled: true
    paths:
      - ${ZEEK_LOG_DIR}/*.log
    parsers:
      - ndjson:
          keys_under_root: true
          add_error_key: true
    fields:
      soc_source: zeek
    fields_under_root: true

  - type: filestream
    id: linux-auditd
    enabled: true
    paths:
      - /var/log/audit/audit.log
    fields:
      soc_source: auditd
    fields_under_root: true

  - type: filestream
    id: falco-alerts
    enabled: true
    paths:
      - /var/log/syslog
    include_lines: ['falco']
    fields:
      soc_source: falco
    fields_under_root: true

filebeat.config.modules:
  path: ${path.config}/modules.d/*.yml
  reload.enabled: false

setup.template.settings:
  index.number_of_shards: 1

output.elasticsearch:
  hosts: ["https://127.0.0.1:${ELASTICSEARCH_PORT}"]
  username: "elastic"
  password: "${ELASTIC_ADMIN_PASSWORD}"
  ssl.verification_mode: none

setup.kibana:
  host: "https://127.0.0.1:${KIBANA_PORT}"
  ssl.verification_mode: none
