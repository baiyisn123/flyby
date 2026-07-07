#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: Scripts/validate_app_store_export.sh EXPORT_PATH

Validates that xcodebuild -exportArchive produced a single non-empty signed
Mac App Store package with the sole complete FlyBy.app payload in the export
directory using pkgutil --check-signature and pkgutil --payload-files.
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

EXPORT_PATH="$1"

if [[ ! -d "$EXPORT_PATH" ]]; then
  echo "error: missing App Store export directory: $EXPORT_PATH" >&2
  exit 1
fi

packages=()
while IFS= read -r package_path; do
  packages+=("$package_path")
done < <(find "$EXPORT_PATH" -maxdepth 1 -type f -name '*.pkg' -print | sort)

if [[ ${#packages[@]} -eq 0 ]]; then
  echo "error: missing App Store export package in $EXPORT_PATH" >&2
  exit 1
fi

if [[ ${#packages[@]} -gt 1 ]]; then
  echo "error: expected one App Store export package in $EXPORT_PATH, found ${#packages[@]}" >&2
  for package_path in "${packages[@]}"; do
    echo "  - $package_path" >&2
  done
  exit 1
fi

package_path="${packages[0]}"
package_name="$(basename "$package_path")"
if [[ ! -s "$package_path" ]]; then
  echo "error: App Store export package is empty: $package_path" >&2
  exit 1
fi

case "$package_name" in
  FlyBy.pkg|FlyBy-*.pkg)
    ;;
  *)
    echo "error: unexpected App Store export package name: $package_name. Expected FlyBy.pkg or FlyBy-*.pkg." >&2
    exit 1
    ;;
esac

unexpected_upload_artifacts=""
while IFS= read -r artifact_path; do
  unexpected_upload_artifacts="${unexpected_upload_artifacts}${artifact_path}
"
done < <(
  find "$EXPORT_PATH" -maxdepth 1 \( \
    -type f \( -name '*.dmg' -o -name '*.zip' -o -name '*.ipa' -o -name '*.tar' -o -name '*.tgz' \) \
    -o -type d -name '*.app' \
  \) -print | sort
)

if [[ -n "$unexpected_upload_artifacts" ]]; then
  echo "error: unexpected App Store export artifact in $EXPORT_PATH" >&2
  echo "expected only the signed package upload artifact:" >&2
  echo "  - $package_path" >&2
  echo "unexpected artifacts:" >&2
  while IFS= read -r unexpected_upload_artifact; do
    [[ -z "$unexpected_upload_artifact" ]] && continue
    echo "  - $unexpected_upload_artifact" >&2
  done <<< "$unexpected_upload_artifacts"
  exit 1
fi

if ! signature_output="$(pkgutil --check-signature "$package_path" 2>&1)"; then
  echo "error: invalid App Store export package signature: $package_path" >&2
  echo "$signature_output" >&2
  exit 1
fi

if ! payload_output="$(pkgutil --payload-files "$package_path" 2>&1)"; then
  echo "error: unable to inspect App Store export package payload: $package_path" >&2
  echo "$payload_output" >&2
  exit 1
fi

payload_contains_entry() {
  local expected_entry="$1"
  local normalized_payload

  while IFS= read -r payload_file; do
    normalized_payload="${payload_file#./}"
    if [[ "$normalized_payload" == "$expected_entry" ]]; then
      return 0
    fi
  done <<< "$payload_output"

  return 1
}

required_payload_entries=(
  "FlyBy.app/Contents/Info.plist"
  "FlyBy.app/Contents/MacOS/FlyByApp"
  "FlyBy.app/Contents/MacOS/flyby"
  "FlyBy.app/Contents/Resources/PrivacyInfo.xcprivacy"
)

missing_payload_entries=()
for required_payload_entry in "${required_payload_entries[@]}"; do
  if ! payload_contains_entry "$required_payload_entry"; then
    missing_payload_entries+=("$required_payload_entry")
  fi
done

if [[ ${#missing_payload_entries[@]} -gt 0 ]]; then
  echo "error: missing FlyBy app payload in App Store export package: $package_path" >&2
  echo "expected payload entries:" >&2
  for missing_payload_entry in "${missing_payload_entries[@]}"; do
    echo "  - $missing_payload_entry" >&2
  done
  exit 1
fi

app_payload_roots=""
extra_app_payload_roots=""
while IFS= read -r payload_file; do
  normalized_payload="${payload_file#./}"
  case "$normalized_payload" in
    *.app/*)
      app_root="${normalized_payload%%/*}"
      if [[ "$app_payload_roots" != *"|$app_root|"* ]]; then
        app_payload_roots="$app_payload_roots|$app_root|"
        if [[ "$app_root" != "FlyBy.app" ]]; then
          extra_app_payload_roots="$extra_app_payload_roots|$app_root|"
        fi
      fi
      ;;
  esac
done <<< "$payload_output"

if [[ -n "$extra_app_payload_roots" ]]; then
  echo "error: unexpected extra app payload in App Store export package: $package_path" >&2
  echo "expected only FlyBy.app, found:" >&2
  app_payload_roots="${app_payload_roots#|}"
  app_payload_roots="${app_payload_roots%|}"
  OLDIFS="$IFS"
  IFS='|'
  for app_root in $app_payload_roots; do
    echo "  - $app_root" >&2
  done
  IFS="$OLDIFS"
  exit 1
fi

unexpected_payload_entries=""
while IFS= read -r payload_file; do
  normalized_payload="${payload_file#./}"
  case "$normalized_payload" in
    ""|"FlyBy.app"|"FlyBy.app/"|"FlyBy.app/"*)
      ;;
    *)
      unexpected_payload_entries="${unexpected_payload_entries}${normalized_payload}
"
      ;;
  esac
done <<< "$payload_output"

if [[ -n "$unexpected_payload_entries" ]]; then
  echo "error: unexpected non-FlyBy payload in App Store export package: $package_path" >&2
  echo "expected only FlyBy.app payload entries, found:" >&2
  while IFS= read -r unexpected_payload_entry; do
    [[ -z "$unexpected_payload_entry" ]] && continue
    echo "  - $unexpected_payload_entry" >&2
  done <<< "$unexpected_payload_entries"
  exit 1
fi

echo "App Store export package is ready: $package_path"
