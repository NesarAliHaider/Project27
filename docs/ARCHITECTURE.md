# Purple Loop SOC Stack Architecture

## Telemetry & Data Flow

```text
+-----------------------------------------------------------------------------+
|                        Ubuntu 24.04 LTS Host / Sensor                       |
|                                                                             |
|  [Network Traffic] ---> NIC (Promiscuous, Offload Disabled)                 |
|                           |                                                 |
|                           +---> Suricata (NIDS/IPS) --> eve.json (Alerts)   |
|                           +---> Zeek (NSM)          --> *.log (JSON)        |
|                                                                             |
|  [Host Telemetry]  ---> Auditd (MITRE rules)  --> /var/log/audit/audit.log  |
|                    ---> Falco (eBPF syscalls) --> syslog / JSON             |
|                    ---> Wazuh Agent / Manager --> HIDS + FIM + SCA + Vuln   |
|                    ---> YARA / Velociraptor   --> DFIR & Malware Hunting    |
+-----------------------------------+-----------------------------------------+
                                    |
          +-------------------------+-------------------------+
          v                         v                         v
+-------------------+    +---------------------+    +--------------------+
|   Wazuh SIEM      |    | Elastic Stack +     |    | Splunk Enterprise  |
| Indexer+Dashboard |    | Elastic Security    |    |   (inputs/props)   |
+---------+---------+    +----------+----------+    +---------+----------+
          |                         |                         |
          +-------------------------+-------------------------+
                                    v
+-----------------------------------------------------------------------------+
|                     OpenSuite SOC Operations Layer (Docker)                 |
|  - OpenSearch & OpenSearch Dashboards (Open SIEM / Security Analytics)      |
|  - TheHive 5 (Incident Response Case Management)                            |
|  - Cortex (Observable Enrichment & Active Responders)                       |
|  - Shuffle SOAR (Automated Incident Playbooks)                              |
|  - CyberChef (Analyst Decoding / Forensics Workbench)                       |
+-----------------------------------------------------------------------------+
```

## Cross-Tool Correlation (`community_id`)

Both **Suricata** (`configs/suricata/suricata-soc.yaml.tpl`) and **Zeek** (`configs/zeek/local-soc.zeek`) enable `community-id` hashing on every flow. Analysts can pivot directly from a Suricata IDS alert in Wazuh, Elastic Security, or Splunk to full Zeek protocol logs (`conn`, `dns`, `http`, `ssl`) using the shared `community_id` field.
