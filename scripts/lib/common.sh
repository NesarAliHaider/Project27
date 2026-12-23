#!/usr/bin/env bash
# ==============================================================================
# Purple Loop SOC Stack - Common Shell Library
# Target OS: Ubuntu 24.04 LTS (Noble Numbat)
# ==============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

SOC_LOG_FILE="${SOC_LOG_FILE:-/var/log/purple-loop-soc-install.log}"
SOC_CREDS_FILE="${SOC_CREDS_FILE:-/root/purple-loop-soc-credentials.txt}"

log_info() {
  local msg="[INFO]  $(date '+%Y-%m-%d %H:%M:%S') - $*"
  echo -e "${BLUE}${msg}${NC}"
  echo "${msg}" >> "${SOC_LOG_FILE}" 2>/dev/null || true
}

log_ok() {
  local msg="[OK]    $(date '+%Y-%m-%d %H:%M:%S') - $*"
  echo -e "${GREEN}${msg}${NC}"
  echo "${msg}" >> "${SOC_LOG_FILE}" 2>/dev/null || true
}

log_warn() {
  local msg="[WARN]  $(date '+%Y-%m-%d %H:%M:%S') - $*"
  echo -e "${YELLOW}${msg}${NC}" >&2
  echo "${msg}" >> "${SOC_LOG_FILE}" 2>/dev/null || true
}

log_error() {
  local msg="[ERROR] $(date '+%Y-%m-%d %H:%M:%S') - $*"
  echo -e "${RED}${msg}${NC}" >&2
  echo "${msg}" >> "${SOC_LOG_FILE}" 2>/dev/null || true
}

log_section() {
  echo -e "\n${CYAN}==============================================================================${NC}"
  echo -e "${CYAN}  $*${NC}"
  echo -e "${CYAN}==============================================================================${NC}"
}

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    log_error "This script must be run as root (use: sudo ./soc-install.sh ...)"
    exit 1
  fi
}

check_ubuntu_24() {
  if [[ ! -f /etc/os-release ]]; then
    log_error "Cannot detect OS (/etc/os-release missing)."
    exit 1
  fi
  # shellcheck disable=SC1091
  source /etc/os-release
  if [[ "${ID:-}" != "ubuntu" ]]; then
    log_error "Unsupported OS: ${ID:-unknown}. This stack is built for Ubuntu 24.04 LTS."
    exit 1
  fi
  if [[ "${VERSION_ID:-}" != "24.04" ]]; then
    log_warn "Detected Ubuntu ${VERSION_ID:-unknown} (${VERSION_CODENAME:-unknown}). Designed for Ubuntu 24.04 (noble); continuing with caution."
  else
    log_ok "Verified OS: Ubuntu ${VERSION_ID} (${VERSION_CODENAME:-noble})"
  fi
}

check_system_resources() {
  local mem_gb disk_gb
  mem_gb=$(awk '/MemTotal/ {printf "%.0f", $2/1024/1024}' /proc/meminfo)
  disk_gb=$(df -BG / | awk 'NR==2 {gsub("G","",$4); print $4}')
  log_info "System resources detected: RAM=${mem_gb}GB, Free Disk=/ (${disk_gb}GB)"

  if (( mem_gb < 8 )); then
    log_warn "Less than 8GB RAM detected (${mem_gb}GB). Full SIEM+NIDS+SOAR stack recommends 16GB-32GB+ RAM. Consider running a single profile (e.g., --profile core-wazuh or --profile nids-only)."
  fi
  if (( disk_gb < 40 )); then
    log_warn "Less than 40GB free disk detected (${disk_gb}GB). Security logs grow fast; ensure >= 100GB for production."
  fi
}

detect_primary_iface() {
  local iface="${1:-auto}"
  if [[ "${iface}" != "auto" && -n "${iface}" ]]; then
    if ip link show "${iface}" &>/dev/null; then
      echo "${iface}"
      return 0
    fi
    log_warn "Configured NIDS_INTERFACE='${iface}' not found; auto-detecting."
  fi
  ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}' \
    || ip -o link show | awk -F': ' '!/lo/{print $2; exit}'
}

generate_secret() {
  local length="${1:-24}"
  openssl rand -base64 48 | tr -dc 'A-Za-z0-9@#%_+=' | head -c "${length}"
}

ensure_credentials() {
  local env_file="$1"
  local changed=0

  declare -A defaults=(
    ["WAZUH_ADMIN_PASSWORD"]="CHANGE_ME_WAZUH_PASS"
    ["ELASTIC_ADMIN_PASSWORD"]="CHANGE_ME_ELASTIC_PASS"
    ["SPLUNK_ADMIN_PASSWORD"]="CHANGE_ME_SPLUNK_PASS"
    ["OPENSEARCH_ADMIN_PASSWORD"]="CHANGE_ME_OPENSEARCH_PASS"
  )

  for var in "${!defaults[@]}"; do
    local current="${!var:-}"
    if [[ -z "${current}" || "${current}" == "${defaults[$var]}" ]]; then
      if [[ "${AUTO_GENERATE_PASSWORDS:-true}" == "true" ]]; then
        local secret
        secret="$(generate_secret 20)"
        export "${var}=${secret}"
        if grep -q "^${var}=" "${env_file}" 2>/dev/null; then
          sed -i "s|^${var}=.*|${var}=\"${secret}\"|" "${env_file}"
        fi
        changed=1
      else
        log_error "${var} still has default placeholder and AUTO_GENERATE_PASSWORDS=false."
        exit 1
      fi
    fi
  done

  if (( changed == 1 )); then
    touch "${SOC_CREDS_FILE}"
    chmod 600 "${SOC_CREDS_FILE}"
    cat > "${SOC_CREDS_FILE}" <<EOF
# Purple Loop SOC Stack - Auto-Generated Credentials ($(date -u '+%Y-%m-%dT%H:%M:%SZ'))
WAZUH_ADMIN_USER=${WAZUH_ADMIN_USER:-admin}
WAZUH_ADMIN_PASSWORD=${WAZUH_ADMIN_PASSWORD}
ELASTIC_ADMIN_PASSWORD=${ELASTIC_ADMIN_PASSWORD}
SPLUNK_ADMIN_USER=${SPLUNK_ADMIN_USER:-admin}
SPLUNK_ADMIN_PASSWORD=${SPLUNK_ADMIN_PASSWORD}
OPENSEARCH_ADMIN_PASSWORD=${OPENSEARCH_ADMIN_PASSWORD}
EOF
    log_ok "Generated strong random passwords and stored them securely in ${SOC_CREDS_FILE} (chmod 600)."
  fi
}

# Ubuntu 24.04 safe GPG keyring installer (replaces deprecated apt-key)
install_apt_keyring() {
  local key_url="$1"
  local keyring_path="$2"
  mkdir -p "$(dirname "${keyring_path}")"
  curl -fsSL "${key_url}" | gpg --batch --yes --dearmor -o "${keyring_path}"
  chmod 644 "${keyring_path}"
}

ufw_allow_port() {
  local port="$1"
  local proto="${2:-tcp}"
  local comment="${3:-SOC Service}"
  if [[ "${ENABLE_UFW:-true}" == "true" ]] && command -v ufw &>/dev/null; then
    ufw allow "${port}/${proto}" comment "${comment}" >/dev/null 2>&1 || true
  fi
}

load_soc_env() {
  local env_file="${1:-}"
  if [[ -n "${env_file}" && -f "${env_file}" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "${env_file}"
    set +a
  fi
}

render_template() {
  local template_file="$1"
  local dest_file="$2"
  local allowed_vars='${HOME_NET} ${NIDS_INTERFACE} ${SURICATA_LOG_DIR} ${ZEEK_LOG_DIR} ${ELASTICSEARCH_PORT} ${ELASTIC_ADMIN_PASSWORD} ${KIBANA_PORT}'
  mkdir -p "$(dirname "${dest_file}")"
  if command -v envsubst &>/dev/null; then
    envsubst "${allowed_vars}" < "${template_file}" > "${dest_file}"
  else
    cp "${template_file}" "${dest_file}"
  fi
}
