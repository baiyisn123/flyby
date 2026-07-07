#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

PRIVACY_ANSWERS_FILE="${PRIVACY_ANSWERS_FILE:-APP_STORE_PRIVACY_ANSWERS.md}"
METADATA_FILE="${METADATA_FILE:-APP_STORE_SUBMISSION.md}"
PRIVACY_POLICY_FILE="${PRIVACY_POLICY_FILE:-PRIVACY_POLICY.md}"
PRIVACY_MANIFEST="${PRIVACY_MANIFEST:-Sources/FlyByApp/Resources/PrivacyInfo.xcprivacy}"

usage() {
  cat <<'USAGE'
Usage: Scripts/check_app_store_privacy_answers.sh

Checks whether APP_STORE_PRIVACY_ANSWERS.md is structurally aligned with the
App Store submission packet, public privacy policy draft, and privacy manifest.

Environment overrides:
  PRIVACY_ANSWERS_FILE   Default: APP_STORE_PRIVACY_ANSWERS.md
  METADATA_FILE          Default: APP_STORE_SUBMISSION.md
  PRIVACY_POLICY_FILE    Default: PRIVACY_POLICY.md
  PRIVACY_MANIFEST       Default: Sources/FlyByApp/Resources/PrivacyInfo.xcprivacy
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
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

structure_problems=()

require_file() {
  local file="$1"
  local label="$2"
  if [[ ! -f "$file" ]]; then
    structure_problems+=("$label is missing: $file")
  fi
}

require_text() {
  local file="$1"
  local label="$2"
  local text="$3"
  if [[ ! -f "$file" ]]; then
    return
  fi
  if ! grep -Fq "$text" "$file"; then
    structure_problems+=("Missing required $label text: $text")
  fi
}

privacy_answer_value() {
  local label="$1"
  local line
  if [[ ! -f "$PRIVACY_ANSWERS_FILE" ]]; then
    echo ""
    return
  fi

  line="$(grep -E "^- ${label}: " "$PRIVACY_ANSWERS_FILE" | head -n 1 || true)"
  if [[ -z "$line" ]]; then
    echo ""
    return
  fi
  echo "${line#*- ${label}: }"
}

require_no_privacy_answer() {
  local label="$1"
  local value
  value="$(privacy_answer_value "$label")"

  if [[ -z "$value" ]]; then
    structure_problems+=("$label is empty")
  elif [[ "$value" != "No" ]]; then
    structure_problems+=("$label must be No")
  fi
}

plist_value() {
  local plist_path="$1"
  local key_path="$2"
  /usr/libexec/PlistBuddy -c "Print $key_path" "$plist_path" 2>/dev/null || true
}

require_plist_value() {
  local key_path="$1"
  local expected="$2"
  local value

  if [[ ! -f "$PRIVACY_MANIFEST" ]]; then
    return
  fi

  value="$(plist_value "$PRIVACY_MANIFEST" "$key_path")"
  if [[ "$value" != "$expected" ]]; then
    structure_problems+=("PrivacyInfo.xcprivacy $key_path must be $expected")
  fi
}

require_empty_plist_array() {
  local key_path="$1"

  if [[ ! -f "$PRIVACY_MANIFEST" ]]; then
    return
  fi

  if ! /usr/libexec/PlistBuddy -c "Print $key_path" "$PRIVACY_MANIFEST" >/dev/null 2>&1; then
    structure_problems+=("PrivacyInfo.xcprivacy $key_path must be empty")
    return
  fi

  if /usr/libexec/PlistBuddy -c "Print $key_path:0" "$PRIVACY_MANIFEST" >/dev/null 2>&1; then
    structure_problems+=("PrivacyInfo.xcprivacy $key_path must be empty")
  fi
}

require_user_defaults_reason() {
  local api_index=0
  local api_type
  local reason_index
  local reason

  if [[ ! -f "$PRIVACY_MANIFEST" ]]; then
    return
  fi

  while /usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index" "$PRIVACY_MANIFEST" >/dev/null 2>&1; do
    api_type="$(plist_value "$PRIVACY_MANIFEST" ":NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPIType")"

    if [[ "$api_type" == "NSPrivacyAccessedAPICategoryUserDefaults" ]]; then
      reason_index=0
      while /usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPITypeReasons:$reason_index" "$PRIVACY_MANIFEST" >/dev/null 2>&1; do
        reason="$(plist_value "$PRIVACY_MANIFEST" ":NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPITypeReasons:$reason_index")"
        if [[ "$reason" == "CA92.1" ]]; then
          return
        fi
        reason_index=$((reason_index + 1))
      done
    fi

    api_index=$((api_index + 1))
  done

  structure_problems+=("PrivacyInfo.xcprivacy must declare NSPrivacyAccessedAPICategoryUserDefaults with reason CA92.1")
}

require_file "$PRIVACY_ANSWERS_FILE" "App Store privacy answers file"
require_file "$METADATA_FILE" "App Store submission metadata file"
require_file "$PRIVACY_POLICY_FILE" "Privacy policy file"
require_file "$PRIVACY_MANIFEST" "Privacy manifest file"

require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "# FlyBy App Store Privacy Answers"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "Data Collection: No"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "Tracking: No"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "Third-Party Advertising: No"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "Analytics: No"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "Linked To User: No"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "UserDefaults"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "local preferences"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "local flight log"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "localhost loopback"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "optional CLI helper"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "PrivacyInfo.xcprivacy"
require_text "$PRIVACY_ANSWERS_FILE" "privacy answer" "PRIVACY_POLICY.md"

require_no_privacy_answer "Data Collection"
require_no_privacy_answer "Tracking"
require_no_privacy_answer "Third-Party Advertising"
require_no_privacy_answer "Analytics"
require_no_privacy_answer "Linked To User"

require_text "$METADATA_FILE" "submission metadata" "App Store privacy answers draft: \`APP_STORE_PRIVACY_ANSWERS.md\`"
require_text "$METADATA_FILE" "submission metadata" "No tracking"
require_text "$METADATA_FILE" "submission metadata" "No collected data"
require_text "$METADATA_FILE" "submission metadata" "UserDefaults"
require_text "$METADATA_FILE" "submission metadata" "localhost loopback"
require_text "$METADATA_FILE" "submission metadata" "PrivacyInfo.xcprivacy"

require_text "$PRIVACY_POLICY_FILE" "privacy policy" "FlyBy does not track you"
require_text "$PRIVACY_POLICY_FILE" "privacy policy" "FlyBy does not collect personal data"
require_text "$PRIVACY_POLICY_FILE" "privacy policy" "does not use analytics, advertising identifiers, or remote telemetry"
require_text "$PRIVACY_POLICY_FILE" "privacy policy" "UserDefaults"
require_text "$PRIVACY_POLICY_FILE" "privacy policy" "localhost loopback"
require_text "$PRIVACY_POLICY_FILE" "privacy policy" "optional command-line bridge"

require_user_defaults_reason
require_plist_value ":NSPrivacyTracking" "false"
require_empty_plist_array ":NSPrivacyTrackingDomains"
require_empty_plist_array ":NSPrivacyCollectedDataTypes"

if [[ ${#structure_problems[@]} -gt 0 ]]; then
  echo "App Store privacy answers are structurally incomplete."
  for problem in "${structure_problems[@]}"; do
    echo "  - $problem"
  done
  exit 1
fi

echo "App Store privacy answers are structurally ready."
