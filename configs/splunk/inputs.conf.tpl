# ==============================================================================
# Splunk Enterprise SOC Inputs (NIDS + HIDS)
# ==============================================================================

[monitor://${SURICATA_LOG_DIR}/eve.json]
disabled = false
index = soc_nids
sourcetype = suricata:eve:json

[monitor://${ZEEK_LOG_DIR}/conn.log]
disabled = false
index = soc_nids
sourcetype = zeek:conn:json

[monitor://${ZEEK_LOG_DIR}/dns.log]
disabled = false
index = soc_nids
sourcetype = zeek:dns:json

[monitor://${ZEEK_LOG_DIR}/http.log]
disabled = false
index = soc_nids
sourcetype = zeek:http:json

[monitor://${ZEEK_LOG_DIR}/ssl.log]
disabled = false
index = soc_nids
sourcetype = zeek:ssl:json

[monitor://${ZEEK_LOG_DIR}/notice.log]
disabled = false
index = soc_nids
sourcetype = zeek:notice:json

[monitor:///var/log/audit/audit.log]
disabled = false
index = soc_hids
sourcetype = linux:audit

[monitor:///var/log/auth.log]
disabled = false
index = soc_hids
sourcetype = linux:auth
