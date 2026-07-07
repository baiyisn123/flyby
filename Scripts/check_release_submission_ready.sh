#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG_FILE="Xcode/FlyByRelease.xcconfig"
ARCHIVE_PATH="${ARCHIVE_PATH:-.build/archives/FlyBy.xcarchive}"
EXPORT_PATH="${EXPORT_PATH:-.build/exports/AppStore}"
SIGNED_APP_PATH="$ARCHIVE_PATH/Products/Applications/FlyBy.app"

usage() {
  cat <<'USAGE'
Usage: Scripts/check_release_submission_ready.sh [--archive-path PATH] [--export-path PATH]

Runs the strict pre-submission gate for the Mac App Store release candidate.
This is intentionally stricter than Scripts/verify_release_gates.sh: it should
fail until signing values, App Store metadata, manual QA signoff, and the
exported App Store package are all final.

Options:
  --archive-path PATH App Store xcarchive to validate.
  --export-path PATH  App Store export directory to validate.
  -h, --help          Show this help text.

Environment:
  FLYBY_SKIP_AUTOMATED_RELEASE_GATES=true
                      Test harness escape hatch only when paired with
                      FLYBY_TEST_HARNESS_ALLOW_SKIP_AUTOMATED_RELEASE_GATES=true.
                      Production runs should leave both unset so
                      Scripts/verify_release_gates.sh runs.

ARCHIVE_PATH and EXPORT_PATH must stay under the project .build directory.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --archive-path)
      if [[ $# -lt 2 ]]; then
        echo "error: --archive-path requires a path" >&2
        exit 2
      fi
      ARCHIVE_PATH="$2"
      SIGNED_APP_PATH="$ARCHIVE_PATH/Products/Applications/FlyBy.app"
      shift 2
      ;;
    --export-path)
      if [[ $# -lt 2 ]]; then
        echo "error: --export-path requires a path" >&2
        exit 2
      fi
      EXPORT_PATH="$2"
      shift 2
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

failures=0

config_value() {
  local key="$1"

  if [[ ! -f "$CONFIG_FILE" ]]; then
    return 0
  fi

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

run_required() {
  local label="$1"
  shift

  echo
  echo "==> $label"
  echo "+ $*"

  if "$@"; then
    echo "ok: $label"
  else
    local status=$?
    failures=$((failures + 1))
    echo "error: $label failed with status $status" >&2
  fi
}

reject_unsafe_submission_path() {
  local label="$1"
  local path="$2"

  echo "error: refusing to use unsafe release submission $label path: ${path:-<empty>}" >&2
  exit 1
}

validate_submission_path() {
  local label="$1"
  local path="$2"
  local required_suffix="$3"
  local parent
  local basename
  local resolved_path

  case "/$path/" in
    *"/../"*)
      reject_unsafe_submission_path "$label" "$path"
      ;;
  esac

  if [[ "$path" != /* ]]; then
    path="$PWD/$path"
  fi

  parent="$(dirname "$path")"
  basename="$(basename "$path")"

  case "$path" in
    ""|"/"|"$PWD"|"$HOME"|"$PWD/.build")
      reject_unsafe_submission_path "$label" "$path"
      ;;
  esac

  case "$basename" in
    ""|"."|"..")
      reject_unsafe_submission_path "$label" "$path"
      ;;
  esac

  if [[ -n "$required_suffix" && "$basename" != *"$required_suffix" ]]; then
    reject_unsafe_submission_path "$label" "$path"
  fi

  case "$path" in
    "$PWD/.build/"*)
      ;;
    *)
      reject_unsafe_submission_path "$label" "$path"
      ;;
  esac

  if [[ -e "$path" || -L "$path" ]]; then
    if [[ ! -d "$path" ]]; then
      reject_unsafe_submission_path "$label" "$path"
    fi
    resolved_path="$(cd "$path" && pwd -P)" || reject_unsafe_submission_path "$label" "$path"
  else
    mkdir -p "$parent"
    parent="$(cd "$parent" && pwd -P)" || reject_unsafe_submission_path "$label" "$path"
    resolved_path="$parent/$basename"
  fi

  case "$resolved_path" in
    "$PWD/.build/"*)
      ;;
    *)
      reject_unsafe_submission_path "$label" "$path"
      ;;
  esac

  printf '%s\n' "$path"
}

ARCHIVE_PATH="$(validate_submission_path "archive" "$ARCHIVE_PATH" ".xcarchive")"
EXPORT_PATH="$(validate_submission_path "export" "$EXPORT_PATH" "")"
SIGNED_APP_PATH="$ARCHIVE_PATH/Products/Applications/FlyBy.app"

echo "FlyBy strict App Store submission readiness gate"
echo "Project root: $PWD"
echo "Archive path: $ARCHIVE_PATH"
echo "Export path: $EXPORT_PATH"

if [[ "${FLYBY_SKIP_AUTOMATED_RELEASE_GATES:-false}" == "true" && "${FLYBY_TEST_HARNESS_ALLOW_SKIP_AUTOMATED_RELEASE_GATES:-false}" != "true" ]]; then
  echo "error: FLYBY_SKIP_AUTOMATED_RELEASE_GATES is reserved for the test harness." >&2
  echo "Set FLYBY_TEST_HARNESS_ALLOW_SKIP_AUTOMATED_RELEASE_GATES=true only in tests, or unset FLYBY_SKIP_AUTOMATED_RELEASE_GATES for release runs." >&2
  exit 2
fi

if [[ "${FLYBY_SKIP_AUTOMATED_RELEASE_GATES:-false}" == "true" ]]; then
  echo
  echo "Skipping automated release gates for test harness."
else
  run_required "Automated non-visual release gates" Scripts/verify_release_gates.sh
fi

run_required "Release signing and export config" Scripts/check_release_config.sh --strict
run_required "App Store submission metadata" Scripts/check_app_store_submission_metadata.sh --strict
run_required "App Store privacy answers" Scripts/check_app_store_privacy_answers.sh
run_required "App Store visual assets" Scripts/check_app_store_visual_assets.sh --strict
run_required "Manual QA signoff" Scripts/check_manual_qa_signoff.sh --strict
run_required "Signed archived app bundle" \
  Scripts/validate_signed_app_bundle.sh \
  "$SIGNED_APP_PATH" \
  "$(config_value FLYBY_PRODUCT_BUNDLE_IDENTIFIER)" \
  "$(config_value FLYBY_PRODUCT_BUNDLE_IDENTIFIER).CLI" \
  "$(config_value FLYBY_DEVELOPMENT_TEAM)" \
  "$(config_value FLYBY_MARKETING_VERSION)" \
  "$(config_value FLYBY_CURRENT_PROJECT_VERSION)"
run_required "Exported App Store package" Scripts/validate_app_store_export.sh "$EXPORT_PATH"

echo
if [[ "$failures" -gt 0 ]]; then
  echo "Release submission readiness failed."
  echo "Fix the failing items above, then rerun this script before uploading to App Store Connect."
  exit 1
fi

echo "Release submission readiness passed."
