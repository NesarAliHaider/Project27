#!/usr/bin/env bash
# ==============================================================================
# Purple Loop SOC Stack - Main Installer Orchestrator (Ubuntu 24.04 LTS)
# Stack: Wazuh (SIEM+HIDS), Elastic Security, Splunk, Suricata, Zeek, OpenSuite
# ==============================================================================

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "${ROOT_DIR}/scripts/lib/common.sh"

ENV_FILE="${ROOT_DIR}/config/soc.env"
PROFILE=""
COMPONENTS_CSV=""
DRY_RUN="false"

usage() {
  cat <<'EOF'
Purple Loop SOC Stack Installer (Ubuntu 24.04 Noble Numbat)

Usage:
  sudo ./soc-install.sh [OPTIONS]

Options:
  --profile <name>        Install a curated SOC profile:
                            full          - All SIEMs (Wazuh, Elastic, Splunk), NIDS (Suricata, Zeek), OpenSuite & HIDS extras
                            core-wazuh    - Wazuh SIEM/HIDS + Suricata + Zeek + HIDS extras
                            core-elastic  - Elastic Stack/Security + Suricata + Zeek + HIDS extras
                            core-splunk   - Splunk Enterprise + Suricata + Zeek + HIDS extras
                            nids-only     - Suricata + Zeek sensor node
                            opensuite     - OpenSearch + TheHive + Cortex + Shuffle SOAR + CyberChef + NIDS
  --components <csv>      Comma-separated custom modules:
                            preflight,wazuh,elastic,splunk,suricata,zeek,opensuite,hids-extras,integrations
  --env <path>            Path to custom .env file (default: config/soc.env)
  --dry-run               Print execution plan without modifying the system
  -h, --help              Show this help message

Examples:
  sudo ./soc-install.sh --profile full
  sudo ./soc-install.sh --profile core-wazuh
  sudo ./soc-install.sh --components preflight,suricata,zeek,elastic,integrations
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --profile)
        PROFILE="${2:-}"
        shift 2
        ;;
      --components)
        COMPONENTS_CSV="${2:-}"
        shift 2
        ;;
      --env)
        ENV_FILE="${2:-}"
        shift 2
        ;;
      --dry-run)
        DRY_RUN="true"
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        log_error "Unknown option: $1"
        usage
        exit 1
        ;;
    esac
  done
}

resolve_modules() {
  if [[ -n "${COMPONENTS_CSV}" ]]; then
    IFS=',' read -r -a MODULES <<< "${COMPONENTS_CSV}"
    return 0
  fi

  local selected_profile="${PROFILE:-${SOC_DEFAULT_PROFILE:-full}}"
  case "${selected_profile}" in
    full)
      MODULES=(preflight wazuh elastic splunk suricata zeek opensuite hids-extras integrations)
      ;;
    core-wazuh)
      MODULES=(preflight wazuh suricata zeek hids-extras integrations)
      ;;
    core-elastic)
      MODULES=(preflight elastic suricata zeek hids-extras integrations)
      ;;
    core-splunk)
      MODULES=(preflight splunk suricata zeek hids-extras integrations)
      ;;
    nids-only)
      MODULES=(preflight suricata zeek)
      ;;
    opensuite)
      MODULES=(preflight suricata zeek opensuite hids-extras integrations)
      ;;
    *)
      log_error "Invalid profile '${selected_profile}'."
      usage
      exit 1
      ;;
  esac
}

load_env() {
  if [[ ! -f "${ENV_FILE}" ]]; then
    log_info "Creating ${ENV_FILE} from config/soc.env.example..."
    cp "${ROOT_DIR}/config/soc.env.example" "${ENV_FILE}"
  fi
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a
}

run_module() {
  local mod="$1"
  local script=""
  case "${mod}" in
    preflight)    script="${ROOT_DIR}/scripts/modules/00-preflight-hardening.sh" ;;
    wazuh)        script="${ROOT_DIR}/scripts/modules/01-wazuh.sh" ;;
    elastic)      script="${ROOT_DIR}/scripts/modules/02-elastic.sh" ;;
    splunk)       script="${ROOT_DIR}/scripts/modules/03-splunk.sh" ;;
    suricata)     script="${ROOT_DIR}/scripts/modules/04-suricata.sh" ;;
    zeek)         script="${ROOT_DIR}/scripts/modules/05-zeek.sh" ;;
    opensuite)    script="${ROOT_DIR}/scripts/modules/06-opensuite.sh" ;;
    hids-extras)  script="${ROOT_DIR}/scripts/modules/07-hids-extras.sh" ;;
    integrations) script="${ROOT_DIR}/scripts/modules/08-integrations.sh" ;;
    *)
      log_error "Unknown module: ${mod}"
      exit 1
      ;;
  esac

  if [[ "${DRY_RUN}" == "true" ]]; then
    log_info "[DRY-RUN] Would execute: ${script}"
    return 0
  fi

  chmod +x "${script}"
  bash "${script}"
}

main() {
  parse_args "$@"
  load_env
  resolve_modules

  log_section "Purple Loop SOC Stack Deployment - Ubuntu 24.04 LTS"
  log_info "Modules queued: ${MODULES[*]}"

  if [[ "${DRY_RUN}" == "true" ]]; then
    for m in "${MODULES[@]}"; do
      run_module "${m}"
    done
    log_ok "Dry-run complete."
    exit 0
  fi

  require_root
  check_ubuntu_24
  check_system_resources
  ensure_credentials "${ENV_FILE}"

  # Re-source env after credential generation
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a

  export NIDS_INTERFACE
  NIDS_INTERFACE="$(detect_primary_iface "${NIDS_INTERFACE:-auto}")"

  for m in "${MODULES[@]}"; do
    run_module "${m}"
  done

  log_section "Deployment Complete"
  log_ok "All selected SOC modules installed successfully!"
  log_info "Run healthcheck: sudo bash ${ROOT_DIR}/scripts/soc-healthcheck.sh"
  log_info "Credentials saved at: ${SOC_CREDS_FILE}"
}

main "$@"
