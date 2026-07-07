#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: Scripts/check_swift_toolchain.sh

Verifies that the release is built with a Swift 5.9 or newer toolchain and that
Package.swift declares the matching minimum SwiftPM manifest version.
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

if [[ ! -f Package.swift ]]; then
  echo "error: Package.swift is missing." >&2
  exit 1
fi

if ! head -n 1 Package.swift | grep -qx '// swift-tools-version: 5\.9'; then
  echo "error: Package.swift must declare // swift-tools-version: 5.9 for the native release baseline." >&2
  exit 1
fi

version_output="${SWIFT_VERSION_OUTPUT:-$(swift --version 2>&1)}"
version_pair="$(printf '%s\n' "$version_output" | sed -nE 's/.*Swift version ([0-9]+)\.([0-9]+).*/\1 \2/p' | head -n 1)"

if [[ -z "$version_pair" ]]; then
  echo "error: could not parse Swift version from: $version_output" >&2
  exit 1
fi

read -r major minor <<< "$version_pair"

if (( major < 5 || (major == 5 && minor < 9) )); then
  echo "error: Swift 5.9 or newer is required, got Swift $major.$minor." >&2
  exit 1
fi

echo "Swift toolchain is release-ready: Swift $major.$minor."
