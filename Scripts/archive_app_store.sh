#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG_FILE="Xcode/FlyByRelease.xcconfig"
EXPORT_OPTIONS_PLIST="Xcode/ExportOptions-AppStore.plist"
ARCHIVE_PATH="${ARCHIVE_PATH:-$PWD/.build/archives/FlyBy.xcarchive}"
EXPORT_PATH="${EXPORT_PATH:-$PWD/.build/exports/AppStore}"
DERIVED_DATA_PATH="${DERIVED_DATA_PATH:-$PWD/.build/XcodeDerivedData-Release}"

usage() {
  cat <<'USAGE'
Usage: Scripts/archive_app_store.sh

Environment overrides:
  ARCHIVE_PATH        Default: .build/archives/FlyBy.xcarchive
  EXPORT_PATH         Default: .build/exports/AppStore
  DERIVED_DATA_PATH   Default: .build/XcodeDerivedData-Release

ARCHIVE_PATH, EXPORT_PATH, and DERIVED_DATA_PATH must stay under the project
.build directory because the preparation steps remove stale archives and
packages before creating the final archive/export, and Xcode writes build
intermediates into DerivedData.
DERIVED_DATA_PATH must stay under the project .build directory.

Before running, set final values in Xcode/FlyByRelease.xcconfig:
  FLYBY_PRODUCT_BUNDLE_IDENTIFIER
  FLYBY_DEVELOPMENT_TEAM
  FLYBY_MARKETING_VERSION
  FLYBY_CURRENT_PROJECT_VERSION
USAGE
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $# -gt 0 ]]; then
  echo "error: unknown argument: $1" >&2
  usage >&2
  exit 2
fi

run() {
  echo
  echo "==> $*"
  "$@"
}

reject_unsafe_derived_data_path() {
  echo "error: refusing to use unsafe App Store DerivedData path: ${1:-<empty>}" >&2
  exit 1
}

validate_derived_data_path() {
  local derived_data_parent
  local derived_data_basename
  local resolved_derived_data_path

  case "/$DERIVED_DATA_PATH/" in
    *"/../"*)
      reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
      ;;
  esac

  if [[ "$DERIVED_DATA_PATH" != /* ]]; then
    DERIVED_DATA_PATH="$PWD/$DERIVED_DATA_PATH"
  fi

  derived_data_parent="$(dirname "$DERIVED_DATA_PATH")"
  derived_data_basename="$(basename "$DERIVED_DATA_PATH")"

  case "$DERIVED_DATA_PATH" in
    ""|"/"|"$PWD"|"$HOME"|"$PWD/.build")
      reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
      ;;
  esac

  case "$derived_data_basename" in
    ""|"."|"..")
      reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
      ;;
  esac

  case "$DERIVED_DATA_PATH" in
    "$PWD/.build/"*)
      ;;
    *)
      reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
      ;;
  esac

  if [[ -e "$DERIVED_DATA_PATH" || -L "$DERIVED_DATA_PATH" ]]; then
    if [[ ! -d "$DERIVED_DATA_PATH" ]]; then
      reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
    fi
    resolved_derived_data_path="$(cd "$DERIVED_DATA_PATH" && pwd -P)" || reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
  else
    mkdir -p "$derived_data_parent"
    derived_data_parent="$(cd "$derived_data_parent" && pwd -P)" || reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
    resolved_derived_data_path="$derived_data_parent/$derived_data_basename"
  fi

  case "$resolved_derived_data_path" in
    "$PWD/.build/"*)
      ;;
    *)
      reject_unsafe_derived_data_path "$DERIVED_DATA_PATH"
      ;;
  esac
}

validate_derived_data_path

run Scripts/check_release_config.sh --strict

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

BUNDLE_ID="$(config_value FLYBY_PRODUCT_BUNDLE_IDENTIFIER)"
TEAM_ID="$(config_value FLYBY_DEVELOPMENT_TEAM)"
MARKETING_VERSION="$(config_value FLYBY_MARKETING_VERSION)"
BUILD_NUMBER="$(config_value FLYBY_CURRENT_PROJECT_VERSION)"
SIGNED_APP_PATH="$ARCHIVE_PATH/Products/Applications/FlyBy.app"

if [[ ! -f "$EXPORT_OPTIONS_PLIST" ]]; then
  echo "error: missing $EXPORT_OPTIONS_PLIST." >&2
  exit 1
fi

echo "Running App Store archive preflight guards"
run Scripts/check_app_store_private_api_guard.sh
run Scripts/check_cli_install_boundary.sh
run Scripts/check_swift_toolchain.sh
run python3 Scripts/generate_xcode_project.py --check
run python3 Scripts/generate_app_icon.py --check

run Scripts/prepare_app_store_archive_path.sh "$ARCHIVE_PATH"
mkdir -p "$DERIVED_DATA_PATH"

echo "Archiving FlyBy for App Store Connect"
echo "  Bundle ID: $BUNDLE_ID"
echo "  Team ID: $TEAM_ID"
echo "  Version: $MARKETING_VERSION ($BUILD_NUMBER)"
echo "  Archive: $ARCHIVE_PATH"
echo "  Export: $EXPORT_PATH"

xcodebuild \
  -project FlyBy.xcodeproj \
  -scheme FlyBy \
  -configuration Release \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  -archivePath "$ARCHIVE_PATH" \
  archive

Scripts/validate_signed_app_bundle.sh "$SIGNED_APP_PATH" "$BUNDLE_ID" "$BUNDLE_ID.CLI" "$TEAM_ID" "$MARKETING_VERSION" "$BUILD_NUMBER"

Scripts/prepare_app_store_export_directory.sh "$EXPORT_PATH"

xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportPath "$EXPORT_PATH" \
  -exportOptionsPlist Xcode/ExportOptions-AppStore.plist

Scripts/validate_app_store_export.sh "$EXPORT_PATH"
