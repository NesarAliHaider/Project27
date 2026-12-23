# ==============================================================================
# Splunk Sourcetype Definitions for Suricata & Zeek JSON
# ==============================================================================

[suricata:eve:json]
KV_MODE = json
TIME_PREFIX = "timestamp"\s*:\s*"
MAX_TIMESTAMP_LOOKAHEAD = 32
SHOULD_LINEMERGE = false
TRUNCATE = 0

[zeek:conn:json]
KV_MODE = json
TIME_FORMAT = %s.%6N
SHOULD_LINEMERGE = false

[zeek:dns:json]
KV_MODE = json
TIME_FORMAT = %s.%6N
SHOULD_LINEMERGE = false

[zeek:http:json]
KV_MODE = json
TIME_FORMAT = %s.%6N
SHOULD_LINEMERGE = false

[zeek:ssl:json]
KV_MODE = json
TIME_FORMAT = %s.%6N
SHOULD_LINEMERGE = false

[zeek:notice:json]
KV_MODE = json
TIME_FORMAT = %s.%6N
SHOULD_LINEMERGE = false
