#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: Scripts/validate_signed_app_bundle.sh APP_PATH EXPECTED_APP_BUNDLE_ID EXPECTED_CLI_BUNDLE_ID EXPECTED_TEAM_ID EXPECTED_MARKETING_VERSION EXPECTED_BUILD_NUMBER

Validates the signed FlyBy app bundle and embedded CLI helper before App Store export.
USAGE
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $# -ne 6 ]]; then
  usage >&2
  exit 2
fi

APP_PATH="$1"
EXPECTED_APP_BUNDLE_ID="$2"
EXPECTED_CLI_BUNDLE_ID="$3"
EXPECTED_TEAM_ID="$4"
EXPECTED_MARKETING_VERSION="$5"
EXPECTED_BUILD_NUMBER="$6"
INFO_PLIST_PATH="$APP_PATH/Contents/Info.plist"
APP_EXECUTABLE_PATH="$APP_PATH/Contents/MacOS/FlyByApp"
CLI_HELPER_PATH="$APP_PATH/Contents/MacOS/flyby"
LEGACY_CLI_HELPER_PATH="$APP_PATH/Contents/Resources/bin/flyby"
PRIVACY_MANIFEST_PATH="$APP_PATH/Contents/Resources/PrivacyInfo.xcprivacy"

assert_contains() {
  local haystack="$1"
  local needle="$2"
  local label="$3"

  if [[ "$haystack" != *"$needle"* ]]; then
    echo "error: expected $label to contain $needle" >&2
    exit 1
  fi
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  local label="$3"

  if [[ "$haystack" == *"$needle"* ]]; then
    echo "error: expected $label to omit $needle" >&2
    exit 1
  fi
}

assert_no_sensitive_entitlements() {
  local signature="$1"
  local label="$2"
  local banned_entitlements=(
    "com.apple.security.device.audio-input"
    "com.apple.security.device.camera"
    "com.apple.security.personal-information.location"
    "com.apple.security.personal-information.addressbook"
    "com.apple.security.personal-information.calendars"
    "com.apple.security.automation.apple-events"
    "com.apple.security.files.user-selected.read-write"
    "com.apple.security.temporary-exception"
  )

  for entitlement in "${banned_entitlements[@]}"; do
    assert_not_contains "$signature" "$entitlement" "$label"
  done
}

assert_plist_value() {
  local plist_path="$1"
  local key_path="$2"
  local expected="$3"
  local label="$4"
  local actual

  actual="$(/usr/libexec/PlistBuddy -c "Print $key_path" "$plist_path" 2>/dev/null || true)"
  if [[ "$actual" != "$expected" ]]; then
    echo "error: expected $label to be $expected, got ${actual:-<missing>}" >&2
    exit 1
  fi
}

assert_plist_missing() {
  local plist_path="$1"
  local key_path="$2"
  local label="$3"

  if /usr/libexec/PlistBuddy -c "Print $key_path" "$plist_path" >/dev/null 2>&1; then
    echo "error: expected $label to be absent" >&2
    exit 1
  fi
}

assert_plist_array_empty() {
  local plist_path="$1"
  local key_path="$2"
  local label="$3"

  if ! /usr/libexec/PlistBuddy -c "Print $key_path" "$plist_path" >/dev/null 2>&1; then
    echo "error: expected $label to exist and be an empty array" >&2
    exit 1
  fi

  if /usr/libexec/PlistBuddy -c "Print $key_path:0" "$plist_path" >/dev/null 2>&1; then
    echo "error: expected $label to be empty" >&2
    exit 1
  fi
}

assert_privacy_manifest_no_tracking_or_collected_data() {
  local plist_path="$1"

  assert_plist_value "$plist_path" ":NSPrivacyTracking" "false" "FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy :NSPrivacyTracking"
  assert_plist_array_empty "$plist_path" ":NSPrivacyTrackingDomains" "FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy :NSPrivacyTrackingDomains"
  assert_plist_array_empty "$plist_path" ":NSPrivacyCollectedDataTypes" "FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy :NSPrivacyCollectedDataTypes"
}

assert_privacy_manifest_required_reason() {
  local plist_path="$1"
  local api_index=0

  while /usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index" "$plist_path" >/dev/null 2>&1; do
    local api_type
    api_type="$(/usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPIType" "$plist_path" 2>/dev/null || true)"

    if [[ "$api_type" == "NSPrivacyAccessedAPICategoryUserDefaults" ]]; then
      local reason_index=0
      while /usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPITypeReasons:$reason_index" "$plist_path" >/dev/null 2>&1; do
        local reason
        reason="$(/usr/libexec/PlistBuddy -c "Print :NSPrivacyAccessedAPITypes:$api_index:NSPrivacyAccessedAPITypeReasons:$reason_index" "$plist_path" 2>/dev/null || true)"
        if [[ "$reason" == "CA92.1" ]]; then
          return 0
        fi
        reason_index=$((reason_index + 1))
      done
    fi

    api_index=$((api_index + 1))
  done

  echo "error: expected FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy to declare NSPrivacyAccessedAPICategoryUserDefaults with reason CA92.1" >&2
  exit 1
}

if [[ ! -d "$APP_PATH" ]]; then
  echo "error: missing app bundle at $APP_PATH" >&2
  exit 1
fi

if [[ ! -f "$INFO_PLIST_PATH" ]]; then
  echo "error: missing Info.plist at FlyBy.app/Contents/Info.plist" >&2
  exit 1
fi

if [[ ! -x "$APP_EXECUTABLE_PATH" ]]; then
  echo "error: missing executable app binary at FlyBy.app/Contents/MacOS/FlyByApp" >&2
  exit 1
fi

if [[ ! -x "$CLI_HELPER_PATH" ]]; then
  echo "error: missing executable CLI helper at FlyBy.app/Contents/MacOS/flyby" >&2
  exit 1
fi

if [[ -e "$LEGACY_CLI_HELPER_PATH" ]]; then
  echo "error: unexpected legacy CLI helper at FlyBy.app/Contents/Resources/bin/flyby; helper must be embedded only at FlyBy.app/Contents/MacOS/flyby" >&2
  exit 1
fi

if [[ ! -f "$PRIVACY_MANIFEST_PATH" ]]; then
  echo "error: missing PrivacyInfo.xcprivacy at FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy" >&2
  exit 1
fi

assert_plist_value "$INFO_PLIST_PATH" ":CFBundleIdentifier" "$EXPECTED_APP_BUNDLE_ID" "FlyBy.app/Contents/Info.plist :CFBundleIdentifier"
assert_plist_value "$INFO_PLIST_PATH" ":CFBundleDisplayName" "FlyBy" "FlyBy.app/Contents/Info.plist :CFBundleDisplayName"
assert_plist_value "$INFO_PLIST_PATH" ":CFBundleShortVersionString" "$EXPECTED_MARKETING_VERSION" "FlyBy.app/Contents/Info.plist :CFBundleShortVersionString"
assert_plist_value "$INFO_PLIST_PATH" ":CFBundleVersion" "$EXPECTED_BUILD_NUMBER" "FlyBy.app/Contents/Info.plist :CFBundleVersion"
assert_plist_value "$INFO_PLIST_PATH" ":LSApplicationCategoryType" "public.app-category.developer-tools" "FlyBy.app/Contents/Info.plist :LSApplicationCategoryType"
assert_plist_value "$INFO_PLIST_PATH" ":LSMinimumSystemVersion" "13.0" "FlyBy.app/Contents/Info.plist :LSMinimumSystemVersion"
assert_plist_value "$INFO_PLIST_PATH" ":LSUIElement" "true" "FlyBy.app/Contents/Info.plist :LSUIElement"
assert_plist_value "$INFO_PLIST_PATH" ":ITSAppUsesNonExemptEncryption" "false" "FlyBy.app/Contents/Info.plist :ITSAppUsesNonExemptEncryption"
assert_plist_value "$INFO_PLIST_PATH" ":CFBundleURLTypes:0:CFBundleURLSchemes:0" "flyby" "FlyBy.app/Contents/Info.plist :CFBundleURLTypes:0:CFBundleURLSchemes:0"
assert_plist_missing "$INFO_PLIST_PATH" ":CFBundleURLTypes:0:CFBundleURLSchemes:1" "FlyBy.app/Contents/Info.plist :CFBundleURLTypes:0:CFBundleURLSchemes:1"
assert_plist_missing "$INFO_PLIST_PATH" ":CFBundleURLTypes:1" "FlyBy.app/Contents/Info.plist :CFBundleURLTypes:1"
assert_plist_value "$INFO_PLIST_PATH" ":NSLocalNetworkUsageDescription" "FlyBy listens on localhost so developer tools and AI workflows can trigger completion flights." "FlyBy.app/Contents/Info.plist :NSLocalNetworkUsageDescription"
assert_privacy_manifest_required_reason "$PRIVACY_MANIFEST_PATH"
assert_privacy_manifest_no_tracking_or_collected_data "$PRIVACY_MANIFEST_PATH"

codesign --verify --deep --strict --verbose=2 "$APP_PATH"
codesign --verify --strict --verbose=2 "$CLI_HELPER_PATH"

APP_SIGNATURE="$(codesign -d -vvv --entitlements :- "$APP_PATH" 2>&1)"
CLI_SIGNATURE="$(codesign -d -vvv --entitlements :- "$CLI_HELPER_PATH" 2>&1)"

assert_contains "$APP_SIGNATURE" "Identifier=$EXPECTED_APP_BUNDLE_ID" "FlyBy app signature"
assert_contains "$APP_SIGNATURE" "TeamIdentifier=$EXPECTED_TEAM_ID" "FlyBy app signature"
assert_contains "$APP_SIGNATURE" "com.apple.security.app-sandbox" "FlyBy app entitlements"
assert_contains "$APP_SIGNATURE" "com.apple.security.network.server" "FlyBy app entitlements"
assert_not_contains "$APP_SIGNATURE" "com.apple.security.network.client" "FlyBy app entitlements"
assert_not_contains "$APP_SIGNATURE" "com.apple.security.inherit" "FlyBy app entitlements"
assert_no_sensitive_entitlements "$APP_SIGNATURE" "FlyBy app entitlements"

assert_contains "$CLI_SIGNATURE" "Identifier=$EXPECTED_CLI_BUNDLE_ID" "FlyBy CLI signature"
assert_contains "$CLI_SIGNATURE" "TeamIdentifier=$EXPECTED_TEAM_ID" "FlyBy CLI signature"
assert_contains "$CLI_SIGNATURE" "com.apple.security.app-sandbox" "FlyBy CLI entitlements"
assert_contains "$CLI_SIGNATURE" "com.apple.security.network.client" "FlyBy CLI entitlements"
assert_not_contains "$CLI_SIGNATURE" "com.apple.security.network.server" "FlyBy CLI entitlements"
assert_not_contains "$CLI_SIGNATURE" "com.apple.security.inherit" "FlyBy CLI entitlements"
assert_no_sensitive_entitlements "$CLI_SIGNATURE" "FlyBy CLI entitlements"

if [[ "${FLYBY_VALIDATE_SPCTL:-0}" == "1" ]]; then
  spctl --assess --type execute "$APP_PATH"
fi

echo "Signed FlyBy app bundle validated."
