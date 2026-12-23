#!/usr/bin/env bash
# ==============================================================================
# Module 00: Ubuntu 24.04 Preflight, Kernel Tuning, UFW & Docker CE
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

run_preflight_hardening() {
  log_section "Module 00: Preflight, System Hardening & Prerequisites (Ubuntu 24.04)"

  export DEBIAN_FRONTEND=noninteractive

  log_info "Updating APT cache and installing baseline SOC dependencies..."
  apt-get update -y
  apt-get install -y --no-install-recommends \
    apt-transport-https \
    ca-certificates \
    curl \
    wget \
    gnupg \
    lsb-release \
    software-properties-common \
    gettext-base \
    jq \
    yq \
    unzip \
    tar \
    ethtool \
    net-tools \
    iproute2 \
    tcpdump \
    tshark \
    ufw \
    chrony \
    python3 \
    python3-pip \
    python3-venv \
    git \
    openssl

  log_info "Enabling NTP time synchronization (chrony) for accurate log correlation..."
  systemctl enable --now chrony || true

  log_info "Applying kernel sysctl tuning for Elasticsearch / OpenSearch / NIDS packet buffers..."
  cat > /etc/sysctl.d/99-purple-loop-soc.conf <<'EOF'
# Required by Elasticsearch / OpenSearch / Wazuh Indexer
vm.max_map_count = 262144
vm.swappiness = 1

# Network & NIDS packet capture tuning
net.core.rmem_max = 67108864
net.core.rmem_default = 33554432
net.core.netdev_max_backlog = 250000
fs.inotify.max_user_watches = 524288
fs.file-max = 2097152
EOF
  sysctl --system >/dev/null

  cat > /etc/security/limits.d/99-purple-loop-soc.conf <<'EOF'
* soft nofile 65536
* hard nofile 65536
* soft memlock unlimited
* hard memlock unlimited
EOF

  if [[ "${ENABLE_UFW:-true}" == "true" ]]; then
    log_info "Configuring UFW firewall baseline (allowing SSH port ${ALLOW_SSH_PORT:-22})..."
    ufw --force default deny incoming >/dev/null
    ufw --force default allow outgoing >/dev/null
    ufw allow "${ALLOW_SSH_PORT:-22}/tcp" comment "SSH Access" >/dev/null
    ufw --force enable >/dev/null
    log_ok "UFW firewall enabled."
  fi

  install_docker_ubuntu24

  local iface
  iface="$(detect_primary_iface "${NIDS_INTERFACE:-auto}")"
  export NIDS_INTERFACE="${iface}"
  log_ok "Primary NIDS capture interface resolved to: ${NIDS_INTERFACE}"
}

install_docker_ubuntu24() {
  if command -v docker &>/dev/null && docker compose version &>/dev/null; then
    log_ok "Docker & Docker Compose v2 already installed."
    return 0
  fi

  log_info "Installing Docker CE + Compose v2 from official Docker Ubuntu 24.04 (noble) repo..."
  install_apt_keyring \
    "https://download.docker.com/linux/ubuntu/gpg" \
    "/etc/apt/keyrings/docker.gpg"

  local arch
  arch="$(dpkg --print-architecture)"
  cat > /etc/apt/sources.list.d/docker.list <<EOF
deb [arch=${arch} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu noble stable
EOF

  apt-get update -y
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  systemctl enable --now docker
  log_ok "Docker CE installed and running."
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  require_root
  check_ubuntu_24
  run_preflight_hardening
fi
