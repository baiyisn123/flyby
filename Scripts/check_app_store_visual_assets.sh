#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

VISUAL_ASSETS_FILE="${VISUAL_ASSETS_FILE:-APP_STORE_VISUAL_ASSETS.md}"
STRICT=false

usage() {
  cat <<'USAGE'
Usage: Scripts/check_app_store_visual_assets.sh [--strict]

Checks whether APP_STORE_VISUAL_ASSETS.md contains the release-owner App Store
screenshot and marketing GIF inventory, and whether final asset paths exist.

Options:
  --strict    Exit non-zero while visual assets are pending or missing.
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

if [[ ! -f "$VISUAL_ASSETS_FILE" ]]; then
  echo "App Store visual assets file is missing: $VISUAL_ASSETS_FILE" >&2
  exit 1
fi

structure_problems=()
readiness_problems=()

require_text() {
  local text="$1"
  if ! grep -Fq "$text" "$VISUAL_ASSETS_FILE"; then
    structure_problems+=("Missing required visual asset text: $text")
  fi
}

field_value() {
  local label="$1"
  local line
  line=$(grep -E "^${label}: " "$VISUAL_ASSETS_FILE" | head -n 1 || true)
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

resolved_asset_path() {
  local value="$1"
  if [[ "$value" == /* ]]; then
    echo "$value"
  else
    echo "$PWD/$value"
  fi
}

record_pending_field() {
  local label="$1"
  local value="$2"

  if [[ -z "$value" ]]; then
    readiness_problems+=("$label is empty")
  elif [[ "$value" == TODO* ]]; then
    readiness_problems+=("$label is still TODO")
  fi
}

check_screenshot_directory() {
  local label="$1"
  local value="$2"
  local path
  local first_image

  if is_pending_value "$value"; then
    return
  fi

  path="$(resolved_asset_path "$value")"
  if [[ ! -d "$path" ]]; then
    readiness_problems+=("$label does not exist: $value")
    return
  fi

  first_image="$(find "$path" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \) -print -quit)"
  if [[ -z "$first_image" ]]; then
    readiness_problems+=("$label must contain at least one PNG or JPEG screenshot")
  fi
}

check_asset_file() {
  local label="$1"
  local value="$2"
  local pattern="$3"
  local description="$4"
  local path
  local basename

  if is_pending_value "$value"; then
    return
  fi

  path="$(resolved_asset_path "$value")"
  if [[ ! -f "$path" ]]; then
    readiness_problems+=("$label does not exist: $value")
    return
  fi

  if [[ ! -s "$path" ]]; then
    readiness_problems+=("$label is empty: $value")
  fi

  basename="$(basename "$path")"
  if [[ ! "$basename" =~ $pattern ]]; then
    readiness_problems+=("$label must be a $description file")
  fi
}

require_text "Overall Status:"
require_text "Release Candidate Build:"
require_text "Asset Owner:"
require_text "Capture Date:"
require_text "App Store Screenshot Directory:"
require_text "Menu Bar Console Screenshot:"
require_text "Settings Screenshot:"
require_text "Marketing GIF:"
require_text "15-second marketing GIF"
require_text "No screenshots or screen control"
require_text "VISUAL_QA_RUNBOOK.md"

overall_status="$(field_value "Overall Status")"
release_candidate_build="$(field_value "Release Candidate Build")"
asset_owner="$(field_value "Asset Owner")"
capture_date="$(field_value "Capture Date")"
app_store_screenshot_directory="$(field_value "App Store Screenshot Directory")"
menu_bar_console_screenshot="$(field_value "Menu Bar Console Screenshot")"
settings_screenshot="$(field_value "Settings Screenshot")"
marketing_gif="$(field_value "Marketing GIF")"

if [[ -z "$overall_status" ]]; then
  readiness_problems+=("Overall Status is empty")
elif [[ "$overall_status" == "PENDING" ]]; then
  readiness_problems+=("Overall Status is still PENDING")
elif [[ "$overall_status" != "READY" ]]; then
  readiness_problems+=("Overall Status must be READY before submission")
fi

record_pending_field "Release Candidate Build" "$release_candidate_build"
record_pending_field "Asset Owner" "$asset_owner"
record_pending_field "Capture Date" "$capture_date"
record_pending_field "App Store Screenshot Directory" "$app_store_screenshot_directory"
record_pending_field "Menu Bar Console Screenshot" "$menu_bar_console_screenshot"
record_pending_field "Settings Screenshot" "$settings_screenshot"
record_pending_field "Marketing GIF" "$marketing_gif"

if ! is_pending_value "$release_candidate_build" && [[ ! "$release_candidate_build" =~ ^[0-9]+(\.[0-9]+){1,2}[[:space:]]\([0-9]+\)$ ]]; then
  readiness_problems+=("Release Candidate Build must use version/build format like 1.0 (42)")
fi

if ! is_pending_value "$capture_date"; then
  if [[ ! "$capture_date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || ! date -j -f "%Y-%m-%d" "$capture_date" "+%Y-%m-%d" >/dev/null 2>&1; then
    readiness_problems+=("Capture Date must use YYYY-MM-DD format")
  elif [[ "$capture_date" > "$(date "+%Y-%m-%d")" ]]; then
    readiness_problems+=("Capture Date must not be in the future")
  fi
fi

if grep -Fq -- "- [ ]" "$VISUAL_ASSETS_FILE"; then
  readiness_problems+=("unchecked visual asset items remain")
fi

check_screenshot_directory "App Store Screenshot Directory" "$app_store_screenshot_directory"
check_asset_file "Menu Bar Console Screenshot" "$menu_bar_console_screenshot" '.*\.(png|PNG|jpg|JPG|jpeg|JPEG)$' "PNG or JPEG screenshot"
check_asset_file "Settings Screenshot" "$settings_screenshot" '.*\.(png|PNG|jpg|JPG|jpeg|JPEG)$' "PNG or JPEG screenshot"
check_asset_file "Marketing GIF" "$marketing_gif" '.*\.(gif|GIF)$' "GIF"

if [[ ${#structure_problems[@]} -gt 0 ]]; then
  echo "App Store visual assets are structurally incomplete."
  for problem in "${structure_problems[@]}"; do
    echo "  - $problem"
  done
  exit 1
fi

if [[ ${#readiness_problems[@]} -gt 0 ]]; then
  echo "App Store visual assets are not ready for submission."
  for problem in "${readiness_problems[@]}"; do
    echo "  - $problem"
  done

  if [[ "$STRICT" == true ]]; then
    exit 1
  fi

  exit 0
fi

echo "App Store visual assets are ready for submission."
