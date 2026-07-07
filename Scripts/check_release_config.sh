#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG_FILE="${CONFIG_FILE:-Xcode/FlyByRelease.xcconfig}"
EXPORT_OPTIONS_PLIST="${EXPORT_OPTIONS_PLIST:-Xcode/ExportOptions-AppStore.plist}"
INFO_PLIST="${INFO_PLIST:-Xcode/Info.plist}"
PRIVACY_MANIFEST="${PRIVACY_MANIFEST:-Sources/FlyByApp/Resources/PrivacyInfo.xcprivacy}"
APP_ENTITLEMENTS_PLIST="${APP_ENTITLEMENTS_PLIST:-Xcode/FlyBy.entitlements}"
CLI_ENTITLEMENTS_PLIST="${CLI_ENTITLEMENTS_PLIST:-Xcode/FlyByCLI.entitlements}"
STRICT=false

usage() {
  cat <<'USAGE'
Usage: Scripts/check_release_config.sh [--strict]

Checks whether Xcode/FlyByRelease.xcconfig has final App Store archive values.

Options:
  --strict    Exit non-zero when a required value is missing or still a placeholder.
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

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Release config file is missing: $CONFIG_FILE" >&2
  exit 1
fi

if [[ ! -f "$EXPORT_OPTIONS_PLIST" ]]; then
  echo "App Store export options file is missing: $EXPORT_OPTIONS_PLIST" >&2
  exit 1
fi

if [[ ! -f "$INFO_PLIST" ]]; then
  echo "Info.plist file is missing: $INFO_PLIST" >&2
  exit 1
fi

if [[ ! -f "$PRIVACY_MANIFEST" ]]; then
  echo "PrivacyInfo.xcprivacy file is missing: $PRIVACY_MANIFEST" >&2
  exit 1
fi

if [[ ! -f "$APP_ENTITLEMENTS_PLIST" ]]; then
  echo "App entitlements file is missing: $APP_ENTITLEMENTS_PLIST" >&2
  exit 1
fi

if [[ ! -f "$CLI_ENTITLEMENTS_PLIST" ]]; then
  echo "CLI entitlements file is missing: $CLI_ENTITLEMENTS_PLIST" >&2
  exit 1
fi

config_value() {
  local key="$1"
  awk -F '=' -v key="$key" '
    $1 ~ "^[[:space:]]*" key "[[:space:]]*$" {
      value = $2
      sub(/[[:space:]]*\/\/.*$/, "", value)
      sub(/[[:space:]]*\/\*.*\*\/[[:space:]]*$/, "", value)
      sub(/^[[:space:]]+/, "", value)
      sub(/[[:space:]]+$/, "", value)
      print value
      exit
    }
  ' "$CONFIG_FILE"
}

plist_value() {
  local plist_path="$1"
  local key_path="$2"
  /usr/libexec/PlistBuddy -c "Print $key_path" "$plist_path" 2>/dev/null || true
}

problems=()
export_option_problems=()
info_plist_problems=()
privacy_manifest_problems=()
entitlement_problems=()

record_missing_value() {
  local key="$1"
  local value="$2"
  if [[ -z "$value" ]]; then
    problems+=("$key is missing")
  fi
}

record_invalid_value() {
  local key="$1"
  local value="$2"
  local pattern="$3"
  local message="$4"
  if [[ -n "$value" && ! "$value" =~ $pattern ]]; then
    problems+=("$key $message")
  fi
}

record_invalid_export_option() {
  local key_path="$1"
  local expected="$2"
  local message="$3"
  local value

  value="$(plist_value "$EXPORT_OPTIONS_PLIST" "$key_path")"
  if [[ "$value" != "$expected" ]]; then
    export_option_problems+=("$message")
  fi
}

record_required_info_plist_value() {
  local key_path="$1"
  local expected="$2"
  local value

  value="$(plist_value "$INFO_PLIST" "$key_path")"
  if [[ "$value" != "$expected" ]]; then
    info_plist_problems+=("Info.plist $key_path must be $expected")
  fi
}

record_forbidden_info_plist_value() {
  local key_path="$1"
  local message="$2"
  local value

  value="$(plist_value "$INFO_PLIST" "$key_path")"
  if [[ -n "$value" ]]; then
    info_plist_problems+=("$message")
  fi
}

record_required_privacy_manifest_value() {
  local key_path="$1"
  local expected="$2"
  local value

  value="$(plist_value "$PRIVACY_MANIFEST" "$key_path")"
  if [[ "$value" != "$expected" ]]; then
    privacy_manifest_problems+=("PrivacyInfo.xcprivacy $key_path must be $expected")
  fi
}

record_empty_privacy_manifest_array() {
  local key_path="$1"

  if ! /usr/libexec/PlistBuddy -c "Print $key_path" "$PRIVACY_MANIFEST" >/dev/null 2>&1; then
    privacy_manifest_problems+=("PrivacyInfo.xcprivacy $key_path must be empty")
    return
  fi

  if /usr/libexec/PlistBuddy -c "Print $key_path:0" "$PRIVACY_MANIFEST" >/dev/null 2>&1; then
    privacy_manifest_problems+=("PrivacyInfo.xcprivacy $key_path must be empty")
  fi
}

record_privacy_manifest_required_reason() {
  local api_index=0

  while /usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index" "$PRIVACY_MANIFEST" >/dev/null 2>&1; do
    local api_type
    api_type="$(plist_value "$PRIVACY_MANIFEST" ":NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPIType")"

    if [[ "$api_type" == "NSPrivacyAccessedAPICategoryUserDefaults" ]]; then
      local reason_index=0
      while /usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPITypeReasons:$reason_index" "$PRIVACY_MANIFEST" >/dev/null 2>&1; do
        local reason
        reason="$(plist_value "$PRIVACY_MANIFEST" ":NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPITypeReasons:$reason_index")"
        if [[ "$reason" == "CA92.1" ]]; then
          return
        fi
        reason_index=$((reason_index + 1))
      done
    fi

    api_index=$((api_index + 1))
  done

  privacy_manifest_problems+=("PrivacyInfo.xcprivacy must declare NSPrivacyAccessedAPICategoryUserDefaults with reason CA92.1")
}

record_required_entitlement() {
  local label="$1"
  local plist_path="$2"
  local entitlement_key="$3"
  local value

  value="$(plist_value "$plist_path" ":$entitlement_key")"
  if [[ "$value" != "true" ]]; then
    entitlement_problems+=("$label entitlements :$entitlement_key must be true")
  fi
}

record_forbidden_entitlement() {
  local label="$1"
  local plist_path="$2"
  local entitlement_key="$3"
  local value

  value="$(plist_value "$plist_path" ":$entitlement_key")"
  if [[ -n "$value" ]]; then
    entitlement_problems+=("$label entitlements must not include $entitlement_key")
  fi
}

record_sensitive_entitlement() {
  local label="$1"
  local plist_path="$2"
  local entitlement_fragment="$3"
  local plist_output

  plist_output="$(/usr/libexec/PlistBuddy -c "Print" "$plist_path" 2>/dev/null || true)"
  if [[ "$plist_output" == *"$entitlement_fragment"* ]]; then
    entitlement_problems+=("$label entitlements must not include sensitive entitlement $entitlement_fragment")
  fi
}

BUNDLE_ID="$(config_value FLYBY_PRODUCT_BUNDLE_IDENTIFIER)"
TEAM_ID="$(config_value FLYBY_DEVELOPMENT_TEAM)"
MARKETING_VERSION="$(config_value FLYBY_MARKETING_VERSION)"
BUILD_NUMBER="$(config_value FLYBY_CURRENT_PROJECT_VERSION)"

record_missing_value FLYBY_PRODUCT_BUNDLE_IDENTIFIER "$BUNDLE_ID"
record_missing_value FLYBY_DEVELOPMENT_TEAM "$TEAM_ID"
record_missing_value FLYBY_MARKETING_VERSION "$MARKETING_VERSION"
record_missing_value FLYBY_CURRENT_PROJECT_VERSION "$BUILD_NUMBER"

if [[ "$BUNDLE_ID" == "app.flyby.FlyBy" ]]; then
  problems+=("FLYBY_PRODUCT_BUNDLE_IDENTIFIER still uses placeholder app.flyby.FlyBy")
fi

record_invalid_value \
  FLYBY_PRODUCT_BUNDLE_IDENTIFIER \
  "$BUNDLE_ID" \
  '^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$' \
  "must be a reverse-DNS bundle identifier"

record_invalid_value \
  FLYBY_DEVELOPMENT_TEAM \
  "$TEAM_ID" \
  '^[A-Z0-9]{10}$' \
  "must be a 10-character Apple Team ID"

record_invalid_value \
  FLYBY_MARKETING_VERSION \
  "$MARKETING_VERSION" \
  '^[0-9]+(\.[0-9]+){0,2}$' \
  "must use dotted numeric version format"

record_invalid_value \
  FLYBY_CURRENT_PROJECT_VERSION \
  "$BUILD_NUMBER" \
  '^[0-9]+$' \
  "must be numeric"

record_invalid_export_option ":method" "app-store-connect" "ExportOptions :method must be app-store-connect"
record_invalid_export_option ":destination" "export" "ExportOptions :destination must be export"
record_invalid_export_option ":signingStyle" "automatic" "ExportOptions :signingStyle must be automatic"
record_invalid_export_option ":manageAppVersionAndBuildNumber" "false" "ExportOptions :manageAppVersionAndBuildNumber must be false"
record_invalid_export_option ":stripSwiftSymbols" "true" "ExportOptions :stripSwiftSymbols must be true"

record_required_info_plist_value ":CFBundleDisplayName" "FlyBy"
record_required_info_plist_value ":LSApplicationCategoryType" "public.app-category.developer-tools"
record_required_info_plist_value ":LSMinimumSystemVersion" "13.0"
record_required_info_plist_value ":LSUIElement" "true"
record_required_info_plist_value ":ITSAppUsesNonExemptEncryption" "false"
record_required_info_plist_value ":NSLocalNetworkUsageDescription" "FlyBy listens on localhost so developer tools and AI workflows can trigger completion flights."
record_required_info_plist_value ":CFBundleURLTypes:0:CFBundleURLSchemes:0" "flyby"
record_forbidden_info_plist_value ":CFBundleURLTypes:0:CFBundleURLSchemes:1" "Info.plist must not declare extra URL schemes"
record_forbidden_info_plist_value ":CFBundleURLTypes:1" "Info.plist must not declare extra URL schemes"

record_privacy_manifest_required_reason
record_required_privacy_manifest_value ":NSPrivacyTracking" "false"
record_empty_privacy_manifest_array ":NSPrivacyTrackingDomains"
record_empty_privacy_manifest_array ":NSPrivacyCollectedDataTypes"

record_required_entitlement "App" "$APP_ENTITLEMENTS_PLIST" "com.apple.security.app-sandbox"
record_required_entitlement "App" "$APP_ENTITLEMENTS_PLIST" "com.apple.security.network.server"
# Watch mode (AI Connect): read-only access to a user-authorized AI session
# folder, persisted across launches via an app-scoped security bookmark.
record_required_entitlement "App" "$APP_ENTITLEMENTS_PLIST" "com.apple.security.files.user-selected.read-only"
record_required_entitlement "App" "$APP_ENTITLEMENTS_PLIST" "com.apple.security.files.bookmarks.app-scope"
record_forbidden_entitlement "App" "$APP_ENTITLEMENTS_PLIST" "com.apple.security.network.client"
record_required_entitlement "CLI" "$CLI_ENTITLEMENTS_PLIST" "com.apple.security.app-sandbox"
record_required_entitlement "CLI" "$CLI_ENTITLEMENTS_PLIST" "com.apple.security.network.client"
record_forbidden_entitlement "CLI" "$CLI_ENTITLEMENTS_PLIST" "com.apple.security.network.server"
# The CLI helper never reads files; only the app target gets file access (Watch).
record_forbidden_entitlement "CLI" "$CLI_ENTITLEMENTS_PLIST" "com.apple.security.files.user-selected.read-only"

for label_and_path in "App|$APP_ENTITLEMENTS_PLIST" "CLI|$CLI_ENTITLEMENTS_PLIST"; do
  entitlement_label="${label_and_path%%|*}"
  entitlement_plist_path="${label_and_path#*|}"
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.device.audio-input"
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.device.camera"
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.personal-information.location"
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.personal-information.addressbook"
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.personal-information.calendars"
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.automation.apple-events"
  # files.user-selected.read-only is the App's Watch baseline (required above) and
  # forbidden for the CLI; read-write stays sensitive for both (Watch is read-only).
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.files.user-selected.read-write"
  record_sensitive_entitlement "$entitlement_label" "$entitlement_plist_path" "com.apple.security.temporary-exception"
done

if [[ ${#problems[@]} -eq 0 && ${#export_option_problems[@]} -eq 0 && ${#info_plist_problems[@]} -eq 0 && ${#privacy_manifest_problems[@]} -eq 0 && ${#entitlement_problems[@]} -eq 0 ]]; then
  echo "Release config is ready for App Store archive."
  echo "  Bundle ID: $BUNDLE_ID"
  echo "  Team ID: $TEAM_ID"
  echo "  Version: $MARKETING_VERSION ($BUILD_NUMBER)"
  exit 0
fi

if [[ ${#problems[@]} -gt 0 ]]; then
  echo "Release config is not ready for App Store archive."
  for problem in "${problems[@]}"; do
    echo "  - $problem"
  done
fi

if [[ ${#export_option_problems[@]} -gt 0 ]]; then
  echo "App Store export options are not ready."
  for problem in "${export_option_problems[@]}"; do
    echo "  - $problem"
  done
fi

if [[ ${#info_plist_problems[@]} -gt 0 ]]; then
  echo "Info.plist baseline is not ready."
  for problem in "${info_plist_problems[@]}"; do
    echo "  - $problem"
  done
fi

if [[ ${#privacy_manifest_problems[@]} -gt 0 ]]; then
  echo "PrivacyInfo.xcprivacy baseline is not ready."
  for problem in "${privacy_manifest_problems[@]}"; do
    echo "  - $problem"
  done
fi

if [[ ${#entitlement_problems[@]} -gt 0 ]]; then
  echo "Entitlement baselines are not ready."
  for problem in "${entitlement_problems[@]}"; do
    echo "  - $problem"
  done
fi

if [[ ${#export_option_problems[@]} -gt 0 || ${#info_plist_problems[@]} -gt 0 || ${#privacy_manifest_problems[@]} -gt 0 || ${#entitlement_problems[@]} -gt 0 || "$STRICT" == true ]]; then
  exit 1
fi

exit 0
