# Purple Loop — Full SOC Stack Deployment (Ubuntu 24.04 LTS)

Automated, modular **`.sh` deployment repository** for building a complete **SOC (Security Operations Center)** combining **SIEM + HIDS + NIDS + SOAR/IR** on **Ubuntu 24.04 LTS (Noble Numbat)**.

## What's Included

| Category | Tools | Purpose |
|---|---|---|
| **SIEM & Security Analytics** | **Wazuh** (Indexer, Manager, Dashboard), **Elastic Stack + Elastic Security** (Elasticsearch, Kibana, Filebeat), **Splunk Enterprise**, **OpenSearch & Dashboards** | Log aggregation, correlation rules, threat hunting, compliance |
| **HIDS & Endpoint / Runtime** | **Wazuh HIDS**, **Linux Auditd** (MITRE ATT&CK rules), **Falco** (Modern eBPF), **YARA**, **Velociraptor** (optional DFIR) | File integrity monitoring, syscall/process monitoring, rootkit & malware detection |
| **NIDS / NSM** | **Suricata** (ET Open rules + `eve.json`), **Zeek** (JSON logs + `community_id`) | Signature IDS/IPS, full network protocol metadata, cross-tool flow correlation |
| **OpenSuite (SOAR / IR / Utilities)** | **TheHive 5**, **Cortex**, **Shuffle SOAR**, **CyberChef** | Case management, automated observable enrichment, SOAR playbooks, analyst decoding |

---

## Quick Start (Ubuntu 24.04 LTS)

```bash
# 1. Clone the repository
git clone https://github.com/NesarAliHaider/Project27.git
```
<!--
# git clone https://github.com/<your-username>/purple-loop-soc.git
# https://github.com/NesarAliHaider/Project27.git
-->
```bash
cd purple-loop-soc

# 2. Configure environment (ports, network interface, passwords)
cp config/soc.env.example config/soc.env
nano config/soc.env

# 3. Preview execution plan (dry-run)
sudo bash soc-install.sh --profile full --dry-run

# 4. Run installer (choose a profile or full stack)
sudo bash soc-install.sh --profile core-wazuh
# Or install everything (requires 32GB+ RAM recommended):
sudo bash soc-install.sh --profile full
```

---

## Available Installation Profiles

| Command | Modules Installed | Recommended RAM |
|---|---|---|
| `--profile full` | All SIEMs (Wazuh, Elastic, Splunk) + Suricata + Zeek + OpenSuite + HIDS Extras | 32–64 GB |
| `--profile core-wazuh` | Wazuh SIEM/HIDS + Suricata + Zeek + Auditd/Falco/YARA | 8–16 GB |
| `--profile core-elastic` | Elasticsearch + Kibana/Elastic Security + Filebeat + Suricata + Zeek + HIDS Extras | 16 GB |
| `--profile core-splunk` | Splunk Enterprise + Suricata + Zeek + HIDS Extras | 16 GB |
| `--profile opensuite` | OpenSearch + TheHive 5 + Cortex + Shuffle SOAR + CyberChef + Suricata + Zeek | 16–24 GB |
| `--profile nids-only` | Suricata + Zeek network sensor node | 4–8 GB |

You can also mix and match components directly:

```bash
sudo bash soc-install.sh --components preflight,suricata,zeek,wazuh,integrations
```

---

## Operations & Verification

```bash
# Check health of all SOC services, ports, containers, and log pipelines
sudo bash scripts/soc-healthcheck.sh

# Start / Stop / Restart / Status across the stack
sudo bash scripts/soc-ctl.sh status
sudo bash scripts/soc-ctl.sh restart

# Clean uninstall / teardown
sudo bash scripts/soc-uninstall.sh
```

Auto-generated credentials (when placeholders are left unchanged in `config/soc.env`) are stored with `chmod 600` at:
- `/root/purple-loop-soc-credentials.txt`
- `/root/wazuh-passwords.txt` (if Wazuh installer generated its keystore)
- `/root/kibana-enrollment-token.txt` (for Elastic 8 Kibana setup)

---

## Repository Layout

- [soc-install.sh](soc-install.sh) — Main orchestrator entrypoint
- [config/soc.env.example](config/soc.env.example) — Master configuration template
- [config/ports-matrix.md](config/ports-matrix.md) — Conflict-free port allocation matrix
- [scripts/lib/common.sh](scripts/lib/common.sh) — Shared logging, Ubuntu 24.04 checks, keyring & credential helpers
- [scripts/modules/](scripts/modules/) — Modular installers (`00-preflight-hardening.sh` through `08-integrations.sh`)
- [configs/](configs/) — Production templates for Auditd, Filebeat, Splunk, Suricata, Wazuh, and Zeek
- [docker/opensuite/docker-compose.yml](docker/opensuite/docker-compose.yml) — OpenSearch, TheHive 5, Cortex, Shuffle SOAR & CyberChef stack
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) & [docs/UBUNTU24-NOTES.md](docs/UBUNTU24-NOTES.md) — Architecture & sizing docs
- [.github/workflows/ci.yml](.github/workflows/ci.yml) — GitHub Actions ShellCheck + `bash -n` + YAML validation

## License

MIT — see [LICENSE](LICENSE).
