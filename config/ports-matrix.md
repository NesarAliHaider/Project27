# SOC Stack Port Allocation Matrix

When deploying multiple SIEM engines onto a single Ubuntu 24.04 host, ports are separated in `config/soc.env` to prevent bind collisions:

| Component | Service | Default Port | Protocol | Notes |
|---|---|---|---|---|
| **Wazuh** | Dashboard | `443` | HTTPS | Web UI |
| **Wazuh** | Indexer | `9200` | HTTPS | OpenSearch-based indexer |
| **Wazuh** | Manager API | `55000` | HTTPS | REST API |
| **Wazuh** | Agent Events | `1514` | TCP | HIDS telemetry ingestion |
| **Wazuh** | Agent Enrollment | `1515` | TCP | Registration service |
| **Elastic** | Elasticsearch | `9201` | HTTPS | Offset from 9200 to coexist with Wazuh |
| **Elastic** | Kibana + Security | `5601` | HTTPS | SIEM + Elastic Security UI |
| **Elastic** | Fleet Server | `8220` | HTTPS | Elastic Agent / Defend |
| **Splunk** | Splunk Web | `8000` | HTTP/S | Splunk SIEM UI |
| **Splunk** | Management API | `8089` | HTTPS | REST API |
| **Splunk** | HEC | `8088` | HTTPS | HTTP Event Collector |
| **Splunk** | Forwarder Receiver | `9997` | TCP | Universal Forwarder ingestion |
| **OpenSuite** | OpenSearch | `9202` | HTTPS | Dockerized OpenSearch engine |
| **OpenSuite** | OpenSearch Dashboards | `5602` | HTTP | Security Analytics UI |
| **OpenSuite** | TheHive 5 | `9000` | HTTP | Incident Response / Case Mgmt |
| **OpenSuite** | Cortex | `9001` | HTTP | Observable analyzers & responders |
| **OpenSuite** | Shuffle SOAR | `3001` / `3443` | HTTP/S | SOAR playbook automation |
| **OpenSuite** | CyberChef | `8085` | HTTP | Analyst decoding utility |
| **DFIR** | Velociraptor GUI | `8889` | HTTPS | Optional endpoint hunting UI |
