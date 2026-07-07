#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: Scripts/check_cli_install_boundary.sh

Scans production sources for Mac App Store-unsafe global CLI installation paths.
FlyBy may generate a user-run install command, but the app must never execute
that command silently. Override SOURCE_ROOTS to scan a custom fixture.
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

SOURCE_ROOTS="${SOURCE_ROOTS:-Sources}"
CLI_INSTALL_PATTERNS=(
  "/usr/local/bin"
  "sudo ln"
  "sudo mkdir"
  "SMJobBless"
  "AuthorizationExecuteWithPrivileges"
)

CLI_INSTALL_EXECUTION_PATTERNS=(
  "Process()"
  "process.run("
  "Process.run"
  "NSWorkspace.shared.open"
  "/bin/sh"
  "osascript"
)

ALLOWED_FILES=(
  "Sources/FlyByCore/CLIInstallCommandFactory.swift"
  "Sources/FlyByCore/CLIBridgeStatus.swift"
  "Sources/FlyByApp/Preferences/FlyBySettingsView.swift"
)

found=false

is_allowed_file() {
  local file_path="$1"

  for allowed in "${ALLOWED_FILES[@]}"; do
    if [[ "$file_path" == "$allowed" || "$file_path" == */"$allowed" ]]; then
      return 0
    fi
  done

  return 1
}

scan_file() {
  local file_path="$1"

  for pattern in "${CLI_INSTALL_EXECUTION_PATTERNS[@]}"; do
    local execution_matches
    execution_matches="$(grep -nF "$pattern" "$file_path" 2>/dev/null || true)"
    if [[ -n "$execution_matches" ]]; then
      if [[ "$found" == false ]]; then
        echo "CLI install boundary guard failed."
        found=true
      fi
      echo "  - $file_path contains App Store-unsafe CLI install execution pattern: $pattern"
      echo "$execution_matches" | sed 's/^/    /'
    fi
  done

  for pattern in "${CLI_INSTALL_PATTERNS[@]}"; do
    if is_allowed_file "$file_path"; then
      continue
    fi

    local matches
    matches="$(grep -nF "$pattern" "$file_path" 2>/dev/null || true)"
    if [[ -n "$matches" ]]; then
      if [[ "$found" == false ]]; then
        echo "CLI install boundary guard failed."
        found=true
      fi
      echo "  - $file_path contains App Store-unsafe CLI install pattern: $pattern"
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

echo "CLI install boundary guard passed."
