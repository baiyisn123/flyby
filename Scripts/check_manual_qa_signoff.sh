#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

SIGNOFF_FILE="${SIGNOFF_FILE:-MANUAL_QA_SIGNOFF.md}"
STRICT=false

usage() {
  cat <<'USAGE'
Usage: Scripts/check_manual_qa_signoff.sh [--strict]

Checks whether MANUAL_QA_SIGNOFF.md contains the release-owner visual QA
signoff and whether manual items are still pending.

Options:
  --strict    Exit non-zero while manual QA signoff is pending.
  -h, --help  Show this help text.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --strict)
      STRICT=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ ! -f "$SIGNOFF_FILE" ]]; then
  echo "Manual QA signoff file is missing: $SIGNOFF_FILE" >&2
  exit 1
fi

structure_problems=()
readiness_problems=()

require_text() {
  local text="$1"
  if ! grep -Fq "$text" "$SIGNOFF_FILE"; then
    structure_problems+=("Missing required manual QA text: $text")
  fi
}

field_value() {
  local label="$1"
  local line
  line=$(grep -E "^${label}: " "$SIGNOFF_FILE" | head -n 1 || true)
  if [[ -z "$line" ]]; then
    echo ""
    return
  fi
  echo "${line#"$label: "}"
}

is_pending_value() {
  local value="$1"
  [[ -z "$value" || "$value" == TODO* ]]
}

require_text "Overall Status:"
require_text "Release Candidate Build:"
require_text "Release Owner:"
require_text "QA Date:"
require_text "Overlay visual parity"
require_text "Hover and click feel"
require_text "Transparent click-through"
require_text "Multi-display routing"
require_text "Menu bar console and Settings"
require_text "Localhost webhook"
require_text "URL scheme trigger"
require_text "Safety behavior"
require_text "App Store screenshots"
require_text "Menu bar console screenshot"
require_text "Settings screenshot"
require_text "15-second marketing GIF"
require_text "no screenshots or screen control"

overall_status="$(field_value "Overall Status")"
release_candidate_build="$(field_value "Release Candidate Build")"
release_owner="$(field_value "Release Owner")"
qa_date="$(field_value "QA Date")"

if [[ -z "$overall_status" ]]; then
  readiness_problems+=("Overall Status is empty")
elif [[ "$overall_status" == "PENDING" ]]; then
  readiness_problems+=("Overall Status is still PENDING")
elif [[ "$overall_status" != "READY" ]]; then
  readiness_problems+=("Overall Status must be READY before submission")
fi

if [[ -z "$release_candidate_build" ]]; then
  readiness_problems+=("Release Candidate Build is empty")
elif [[ "$release_candidate_build" == TODO* ]]; then
  readiness_problems+=("Release Candidate Build is still TODO")
elif [[ ! "$release_candidate_build" =~ ^[0-9]+(\.[0-9]+){1,2}[[:space:]]\([0-9]+\)$ ]]; then
  readiness_problems+=("Release Candidate Build must use version/build format like 1.0 (42)")
fi

if [[ -z "$release_owner" ]]; then
  readiness_problems+=("Release Owner is empty")
elif [[ "$release_owner" == TODO* ]]; then
  readiness_problems+=("Release Owner is still TODO")
fi

if [[ -z "$qa_date" ]]; then
  readiness_problems+=("QA Date is empty")
elif [[ "$qa_date" == TODO* ]]; then
  readiness_problems+=("QA Date is still TODO")
elif [[ ! "$qa_date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || ! date -j -f "%Y-%m-%d" "$qa_date" "+%Y-%m-%d" >/dev/null 2>&1; then
  readiness_problems+=("QA Date must use YYYY-MM-DD format")
elif [[ "$qa_date" > "$(date "+%Y-%m-%d")" ]]; then
  readiness_problems+=("QA Date must not be in the future")
fi

if grep -Fq -- "- [ ]" "$SIGNOFF_FILE"; then
  readiness_problems+=("unchecked manual QA items remain")
fi

if [[ ${#structure_problems[@]} -gt 0 ]]; then
  echo "Manual QA signoff is structurally incomplete."
  for problem in "${structure_problems[@]}"; do
    echo "  - $problem"
  done
  exit 1
fi

if [[ ${#readiness_problems[@]} -gt 0 ]]; then
  echo "Manual QA signoff is not ready for submission."
  for problem in "${readiness_problems[@]}"; do
    echo "  - $problem"
  done

  if [[ "$STRICT" == true ]]; then
    exit 1
  fi

  exit 0
fi

echo "Manual QA signoff is ready for submission."
