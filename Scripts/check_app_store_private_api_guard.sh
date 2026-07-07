#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: Scripts/check_app_store_private_api_guard.sh

Scans production sources for known private Focus / Do Not Disturb API probes that
would risk Mac App Store review. Override SOURCE_ROOTS to scan a custom fixture.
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

SOURCE_ROOTS="${SOURCE_ROOTS:-Sources Xcode Package.swift}"
BANNED_PATTERNS=(
  "INFocusStatusCenter"
  "FocusStatusCenter"
  "DoNotDisturb"
  "NCDoNotDisturb"
  "DNDStatus"
  "com.apple.ncprefs"
  "com.apple.notificationcenter"
  "com.apple.controlcenter"
  "com.apple.donotdisturb"
)

found=false

scan_file() {
  local file_path="$1"

  for pattern in "${BANNED_PATTERNS[@]}"; do
    local matches
    matches="$(grep -nF "$pattern" "$file_path" 2>/dev/null || true)"
    if [[ -n "$matches" ]]; then
      if [[ "$found" == false ]]; then
        echo "Private API guard failed."
        found=true
      fi
      echo "  - $file_path contains forbidden pattern: $pattern"
      echo "$matches" | sed 's/^/    /'
    fi
  done
}

scan_root() {
  local root_path="$1"

  if [[ -d "$root_path" ]]; then
    while IFS= read -r -d '' file_path; do
      scan_file "$file_path"
    done < <(
      find "$root_path" -type f \
        \( -name '*.swift' -o -name '*.plist' -o -name '*.entitlements' -o -name '*.xcconfig' -o -name 'Package.swift' \) \
        -print0
    )
  elif [[ -f "$root_path" ]]; then
    scan_file "$root_path"
  fi
}

for root in $SOURCE_ROOTS; do
  scan_root "$root"
done

if [[ "$found" == true ]]; then
  exit 1
fi

echo "App Store private API guard passed."
