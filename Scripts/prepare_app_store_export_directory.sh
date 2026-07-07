#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: Scripts/prepare_app_store_export_directory.sh EXPORT_PATH

Removes stale App Store export artifacts under the project .build directory
before xcodebuild -exportArchive writes the final package.
USAGE
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $# -ne 1 ]]; then
  usage >&2
  exit 2
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
CALLER_PWD="$(pwd -P)"
EXPORT_PATH="$1"

reject_unsafe_path() {
  echo "error: refusing to clean unsafe App Store export path: ${1:-<empty>}" >&2
  exit 1
}

case "/$EXPORT_PATH/" in
  *"/../"*)
    reject_unsafe_path "$EXPORT_PATH"
    ;;
esac

if [[ "$EXPORT_PATH" != /* ]]; then
  EXPORT_PATH="$CALLER_PWD/$EXPORT_PATH"
fi

EXPORT_PARENT="$(dirname "$EXPORT_PATH")"
EXPORT_BASENAME="$(basename "$EXPORT_PATH")"

case "$EXPORT_BASENAME" in
  ""|"."|"..")
    reject_unsafe_path "$EXPORT_PATH"
    ;;
esac

mkdir -p "$EXPORT_PARENT"
EXPORT_PARENT="$(cd "$EXPORT_PARENT" && pwd -P)"
EXPORT_PATH="$EXPORT_PARENT/$EXPORT_BASENAME"

case "$EXPORT_PATH" in
  ""|"/"|"$CALLER_PWD"|"$HOME"|"$PROJECT_ROOT")
    reject_unsafe_path "$EXPORT_PATH"
    ;;
esac

case "$EXPORT_PATH" in
  "$PROJECT_ROOT/.build/"*)
    ;;
  *)
    reject_unsafe_path "$EXPORT_PATH"
    ;;
esac

rm -rf -- "$EXPORT_PATH"
mkdir -p "$EXPORT_PATH"

echo "Prepared clean App Store export directory: $EXPORT_PATH"
