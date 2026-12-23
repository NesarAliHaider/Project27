#!/usr/bin/env bash
# ==============================================================================
# Module 07: HIDS & DFIR Extras (Auditd MITRE Rules, Falco eBPF, YARA, Velociraptor)
# Target OS: Ubuntu 24.04 Noble Numbat
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

install_auditd_soc() {
  log_info "Installing Linux auditd + MITRE ATT&CK SOC audit rules..."
  apt-get install -y auditd audispd-plugins
  cp "${ROOT_DIR}/configs/auditd/99-soc-audit.rules" /etc/audit/rules.d/99-soc-audit.rules
  augenrules --load || true
  systemctl enable --now auditd
  log_ok "Auditd configured with MITRE ATT&CK rules."
}

install_falco_soc() {
  log_info "Installing Falco (Modern eBPF Runtime HIDS) for Ubuntu 24.04..."
  install_apt_keyring \
    "https://falco.org/repo/falcosecurity-packages.asc" \
    "/usr/share/keyrings/falco-archive-keyring.gpg"

  echo "deb [signed-by=/usr/share/keyrings/falco-archive-keyring.gpg] https://download.falco.org/packages/deb stable main" \
    > /etc/apt/sources.list.d/falcosecurity.list

  apt-get update -y
  DEBIAN_FRONTEND=noninteractive FALCO_FRONTEND=noninteractive apt-get install -y falco
  systemctl enable --now falco-modern-bpf || systemctl enable --now falco || true
  log_ok "Falco eBPF runtime security installed."
}

install_yara_soc() {
  log_info "Installing YARA malware pattern matcher + community rules directory..."
  apt-get install -y yara
  mkdir -p /opt/purple-loop/yara-rules
  if [[ ! -d /opt/purple-loop/yara-rules/signature-base ]]; then
    git clone --depth 1 https://github.com/Neo23x0/signature-base.git /opt/purple-loop/yara-rules/signature-base || true
  fi
  log_ok "YARA installed with rules in /opt/purple-loop/yara-rules."
}

install_velociraptor_soc() {
  log_info "Installing Velociraptor ${VELOCIRAPTOR_VERSION:-v0.73.3} DFIR Server..."
  local vr_dir="/opt/purple-loop/velociraptor"
  mkdir -p "${vr_dir}"
  local ver="${VELOCIRAPTOR_VERSION:-v0.73.3}"
  local bin_url="https://github.com/Velocidex/velociraptor/releases/download/${ver}/velociraptor-${ver}-linux-amd64"
  curl -fL --retry 3 -o "${vr_dir}/velociraptor" "${bin_url}"
  chmod +x "${vr_dir}/velociraptor"
  ufw_allow_port "${VELOCIRAPTOR_PORT:-8889}" tcp "Velociraptor DFIR GUI"
  log_ok "Velociraptor binary staged at ${vr_dir}/velociraptor (run 'velociraptor config generate -i' to initialize certs)."
}

install_hids_extras() {
  log_section "Module 07: Installing HIDS & DFIR Extras"
  export DEBIAN_FRONTEND=noninteractive

  [[ "${INSTALL_AUDITD:-true}" == "true" ]] && install_auditd_soc
  [[ "${INSTALL_FALCO:-true}" == "true" ]] && install_falco_soc
  [[ "${INSTALL_YARA:-true}" == "true" ]] && install_yara_soc
  [[ "${INSTALL_VELOCIRAPTOR:-false}" == "true" ]] && install_velociraptor_soc

  log_ok "HIDS & DFIR extras completed."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  load_soc_env "${ROOT_DIR}/config/soc.env"
  install_hids_extras
fi
