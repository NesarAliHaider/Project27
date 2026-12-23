# ==============================================================================
# Purple Loop SOC Zeek Policy Overlay
# Enables JSON logging & Community ID for cross-tool correlation with Suricata
# ==============================================================================

@load policy/tuning/json-logs.zeek
@load policy/protocols/conn/community-id-logging
@load policy/frameworks/software/vulnerable
@load policy/protocols/ssl/validate-certs
@load policy/protocols/ssh/detect-bruteforcing

redef LogAscii::use_json = T;
redef LogAscii::json_timestamps = JSON::TS_ISO8601;
