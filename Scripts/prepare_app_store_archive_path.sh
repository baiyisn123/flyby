#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: Scripts/prepare_app_store_archive_path.sh ARCHIVE_PATH

Removes stale App Store .xcarchive artifacts under the project .build directory
before xcodebuild archive writes the final archive.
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
ARCHIVE_PATH="$1"

reject_unsafe_path() {
  echo "error: refusing to clean unsafe App Store archive path: ${1:-<empty>}" >&2
  exit 1
}

case "/$ARCHIVE_PATH/" in
  *"/../"*)
    reject_unsafe_path "$ARCHIVE_PATH"
    ;;
esac

if [[ "$ARCHIVE_PATH" != /* ]]; then
  ARCHIVE_PATH="$CALLER_PWD/$ARCHIVE_PATH"
fi

ARCHIVE_PARENT="$(dirname "$ARCHIVE_PATH")"
ARCHIVE_BASENAME="$(basename "$ARCHIVE_PATH")"

case "$ARCHIVE_BASENAME" in
  ""|"."|".."|*.xcarchive)
    ;;
  *)
    reject_unsafe_path "$ARCHIVE_PATH"
    ;;
esac

case "$ARCHIVE_BASENAME" in
  ""|"."|"..")
    reject_unsafe_path "$ARCHIVE_PATH"
    ;;
esac

mkdir -p "$ARCHIVE_PARENT"
ARCHIVE_PARENT="$(cd "$ARCHIVE_PARENT" && pwd -P)"
ARCHIVE_PATH="$ARCHIVE_PARENT/$ARCHIVE_BASENAME"

case "$ARCHIVE_PATH" in
  ""|"/"|"$CALLER_PWD"|"$HOME"|"$PROJECT_ROOT")
    reject_unsafe_path "$ARCHIVE_PATH"
    ;;
esac

case "$ARCHIVE_PATH" in
  "$PROJECT_ROOT/.build/"*)
    ;;
  *)
    reject_unsafe_path "$ARCHIVE_PATH"
    ;;
esac

rm -rf -- "$ARCHIVE_PATH"
mkdir -p "$ARCHIVE_PARENT"

echo "Prepared clean App Store archive path: $ARCHIVE_PATH"
