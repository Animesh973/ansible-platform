#!/usr/bin/env bash
set -euo pipefail

# Runs an Ansible playbook with per-run execution logs, JUnit XML reports, and a text summary.
# Usage:
#   ./scripts/run-with-report.sh <dev|prod> <playbook> [extra ansible-playbook args...]
# Example:
#   ./scripts/run-with-report.sh dev playbooks/site.yml --check --diff

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ANSIBLE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

ENV_NAME="${1:?Usage: $0 <dev|prod> <playbook> [extra args...]}"
PLAYBOOK="${2:?Usage: $0 <dev|prod> <playbook> [extra args...]}"
shift 2

if [[ "$ENV_NAME" != "dev" && "$ENV_NAME" != "prod" ]]; then
  echo "ERROR: Environment must be 'dev' or 'prod'." >&2
  exit 1
fi

INVENTORY_DIR="${ANSIBLE_DIR}/inventories/${ENV_NAME}"
if [[ ! -d "$INVENTORY_DIR" ]]; then
  echo "ERROR: Inventory directory not found: ${INVENTORY_DIR}" >&2
  exit 1
fi

TS="$(date -u +"%Y%m%dT%H%M%SZ")"
LOG_DIR="${ANSIBLE_DIR}/logs"
REPORT_DIR="${LOG_DIR}/reports"
mkdir -p "$LOG_DIR" "$REPORT_DIR"

RUN_LOG="${LOG_DIR}/ansible-${ENV_NAME}-${TS}.log"
SUMMARY_FILE="${REPORT_DIR}/summary-${ENV_NAME}-${TS}.txt"

START_EPOCH="$(date +%s)"
START_UTC="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

cd "$ANSIBLE_DIR"

export ANSIBLE_LOG_PATH="$RUN_LOG"
export JUNIT_OUTPUT_DIR="$REPORT_DIR"
export JUNIT_HIDE_TASK_ARGUMENTS="true"

set +e
ansible-playbook -i "$INVENTORY_DIR" "$PLAYBOOK" "$@"
EXIT_CODE=$?
set -e

END_EPOCH="$(date +%s)"
END_UTC="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
DURATION_SEC=$((END_EPOCH - START_EPOCH))

{
  echo "=== Veridox Ansible Execution Report ==="
  echo "Environment : ${ENV_NAME}"
  echo "Playbook    : ${PLAYBOOK}"
  echo "Extra Args  : ${*:-none}"
  echo "Started UTC : ${START_UTC}"
  echo "Finished UTC: ${END_UTC}"
  echo "Duration    : ${DURATION_SEC}s"
  echo "Exit Code   : ${EXIT_CODE}"
  echo "Status      : $([ "$EXIT_CODE" -eq 0 ] && echo SUCCESS || echo FAILED)"
  echo "Run Log     : ${RUN_LOG}"
  echo "JUnit Dir   : ${REPORT_DIR}"
  echo ""
  echo "=== PLAY RECAP ==="
  grep -A 50 "PLAY RECAP" "$RUN_LOG" || echo "(no PLAY RECAP recorded)"
} > "$SUMMARY_FILE"

cat "$SUMMARY_FILE"
exit "$EXIT_CODE"
