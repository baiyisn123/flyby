#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

DERIVED_DATA_PATH="${DERIVED_DATA_PATH:-$PWD/.build/XcodeDerivedData}"
SWIFTPM_CACHE_PATH="${SWIFTPM_CACHE_PATH:-.build/swiftpm-cache}"
CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-.build/clang-module-cache}"

# DERIVED_DATA_PATH must stay under the project .build directory so automated
# release gates keep Xcode intermediates local to the checked-out workspace.

run() {
  echo
  echo "==> $*"
  "$@"
}

reject_unsafe_derived_data_path() {
  echo "error: refusing to use unsafe automated release DerivedData path: ${1:-<empty>}" >&2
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
HELPER_PATH="$DERIVED_DATA_PATH/Build/Products/Debug/FlyBy.app/Contents/MacOS/flyby"

echo "FlyBy automated release gates"
echo "Project root: $PWD"

run Scripts/check_release_config.sh
run Scripts/check_app_store_submission_metadata.sh
run Scripts/check_app_store_privacy_answers.sh
run Scripts/check_app_store_visual_assets.sh
run Scripts/check_manual_qa_signoff.sh
run Scripts/check_app_store_private_api_guard.sh
run Scripts/check_cli_install_boundary.sh
run Scripts/check_swift_toolchain.sh
run python3 Scripts/generate_xcode_project.py --check
run python3 Scripts/generate_app_icon.py --check
run env CLANG_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" swift test --cache-path "$SWIFTPM_CACHE_PATH"
run env CLANG_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" swift build --cache-path "$SWIFTPM_CACHE_PATH"

run xcodebuild -list -project FlyBy.xcodeproj
run xcodebuild \
  -project FlyBy.xcodeproj \
  -scheme FlyBy \
  -configuration Debug \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  CODE_SIGNING_ALLOWED=NO \
  build
run xcodebuild \
  -project FlyBy.xcodeproj \
  -scheme FlyBy \
  -configuration Debug \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  CODE_SIGNING_ALLOWED=NO \
  -destination 'platform=macOS' test
run xcodebuild \
  -project FlyBy.xcodeproj \
  -scheme FlyByCLI \
  -configuration Debug \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  CODE_SIGNING_ALLOWED=NO \
  build

if [[ ! -x "$HELPER_PATH" ]]; then
  echo "error: missing executable bundled CLI helper at $HELPER_PATH" >&2
  exit 1
fi
run "$HELPER_PATH" --help
run Scripts/archive_app_store.sh --help

echo
echo "Automated release gates passed."
echo "Manual visual QA remains required for overlay appearance, animation fidelity, hover/click feel, multi-display routing, and the 15-second marketing GIF."
echo "App Store archive/export still requires final values in Xcode/FlyByRelease.xcconfig."
