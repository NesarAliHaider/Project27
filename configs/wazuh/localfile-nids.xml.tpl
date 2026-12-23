  <!-- Purple Loop SOC NIDS Telemetry Ingestion (Suricata + Zeek) -->
  <localfile>
    <log_format>json</log_format>
    <location>${SURICATA_LOG_DIR}/eve.json</location>
  </localfile>

  <localfile>
    <log_format>json</log_format>
    <location>${ZEEK_LOG_DIR}/conn.log</location>
  </localfile>

  <localfile>
    <log_format>json</log_format>
    <location>${ZEEK_LOG_DIR}/dns.log</location>
  </localfile>

  <localfile>
    <log_format>json</log_format>
    <location>${ZEEK_LOG_DIR}/http.log</location>
  </localfile>

  <localfile>
    <log_format>json</log_format>
    <location>${ZEEK_LOG_DIR}/ssl.log</location>
  </localfile>

  <localfile>
    <log_format>json</log_format>
    <location>${ZEEK_LOG_DIR}/notice.log</location>
  </localfile>
