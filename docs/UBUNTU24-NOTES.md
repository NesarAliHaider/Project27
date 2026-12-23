# Ubuntu 24.04 LTS (Noble Numbat) Notes & Sizing Guide

## Why Ubuntu 24.04 Specifics Matter

1. **No `apt-key`**: Deprecated/removed in Ubuntu 24.04. All scripts store GPG keys under `/etc/apt/keyrings/` or `/usr/share/keyrings/` with explicit `signed-by=` repository definitions.
2. **Zeek OBS Repository**: Uses `xUbuntu_24.04` directly from OpenSUSE Build Service.
3. **Falco Modern eBPF**: Ubuntu 24.04 ships with Linux Kernel 6.8+, supporting Falco's `modern_ebpf` driver out of the box without building external kernel modules.
4. **NIC Offloading**: Suricata and Zeek disable `gro`, `lro`, `tso`, and `gso` via `suricata-nic-tune.service` so segmented packets aren't missed.

## Recommended Hardware Sizing

| Profile | CPU | RAM | Disk (SSD/NVMe) | Use Case |
|---|---|---|---|---|
| `nids-only` | 4 vCPU | 4–8 GB | 50 GB+ | Dedicated network sensor |
| `core-wazuh` | 4–8 vCPU | 8–16 GB | 100 GB+ | Production HIDS + NIDS + Wazuh SIEM |
| `core-elastic` | 8 vCPU | 16 GB | 150 GB+ | Elastic Security SIEM + NIDS |
| `core-splunk` | 8 vCPU | 16 GB | 150 GB+ | Splunk SIEM + NIDS |
| `opensuite` | 8 vCPU | 16–24 GB | 150 GB+ | OpenSearch + TheHive + Cortex + Shuffle + NIDS |
| `full` | 16+ vCPU | 32–64 GB | 300 GB+ | Full lab / multi-SIEM Purple Team & SOC range |
