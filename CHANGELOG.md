# Changelog

## v1.0.0 (2026-12-23)

- Initial release for Ubuntu 24.04 LTS (Noble Numbat).
- Added modular `.sh` installers for Wazuh, Elastic Stack + Elastic Security, Splunk Enterprise, Suricata, Zeek, OpenSuite (OpenSearch, TheHive 5, Cortex, Shuffle SOAR, CyberChef), and HIDS extras (Auditd, Falco eBPF, YARA, Velociraptor).
- Added automatic NIDS/HIDS -> SIEM telemetry integration module (`08-integrations.sh`).
- Added `soc-ctl.sh`, `soc-healthcheck.sh`, `soc-uninstall.sh`, and GitHub Actions CI (`shellcheck` + `bash -n` + `yamllint`).
