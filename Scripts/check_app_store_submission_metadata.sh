#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

METADATA_FILE="${METADATA_FILE:-APP_STORE_SUBMISSION.md}"
STRICT=false

usage() {
  cat <<'USAGE'
Usage: Scripts/check_app_store_submission_metadata.sh [--strict]

Checks whether APP_STORE_SUBMISSION.md has the App Store Connect submission
packet and whether final storefront metadata has replaced TODO placeholders.

Options:
  --strict    Exit non-zero while storefront metadata placeholders remain.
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

if [[ ! -f "$METADATA_FILE" ]]; then
  echo "App Store submission metadata file is missing: $METADATA_FILE" >&2
  exit 1
fi

structure_problems=()
readiness_problems=()

require_text() {
  local text="$1"
  if ! grep -Fq "$text" "$METADATA_FILE"; then
    structure_problems+=("Missing required metadata text: $text")
  fi
}

require_text "## App Store Connect Metadata"
require_text "App Name: FlyBy"
require_text "Subtitle:"
require_text "Promotional Text:"
require_text "Primary Category: Developer Tools"
require_text "SKU:"
require_text "Copyright:"
require_text "Age Rating:"
require_text "Age Rating Questionnaire:"
require_text "Price Tier:"
require_text "Support URL:"
require_text "Marketing URL:"
require_text "Privacy Policy URL:"
require_text "Keywords:"
require_text "## Product Description"
require_text "## Privacy And Data"
require_text "No tracking"
require_text "No collected data"
require_text "UserDefaults"
require_text "localhost"
require_text "## App Review Information"
require_text "App Review Contact Name:"
require_text "App Review Contact Email:"
require_text "App Review Contact Phone:"
require_text "Sign-in Required:"
require_text "Demo Account:"
require_text "## Review Notes"
require_text "App Review Notes Text:"
require_text "MAS_REVIEW_NOTES.md"
require_text "## Assets To Capture"
require_text "15-second marketing GIF"

field_value() {
  local label="$1"
  local line
  line=$(grep -E "^- ${label}: " "$METADATA_FILE" | head -n 1 || true)
  if [[ -z "$line" ]]; then
    echo ""
    return
  fi
  echo "${line#*- ${label}: }"
}

section_value() {
  local heading="$1"
  local next_heading="$2"

  awk -v heading="$heading" -v next_heading="$next_heading" '
    $0 == heading {
      in_section = 1
      next
    }
    in_section && $0 == next_heading {
      exit
    }
    in_section {
      print
    }
  ' "$METADATA_FILE" | awk '
    {
      lines[NR] = $0
    }
    END {
      start = 1
      while (start <= NR && lines[start] ~ /^[[:space:]]*$/) {
        start++
      }
      finish = NR
      while (finish >= start && lines[finish] ~ /^[[:space:]]*$/) {
        finish--
      }
      for (line_index = start; line_index <= finish; line_index++) {
        print lines[line_index]
      }
    }
  '
}

require_https_url_when_final() {
  local label="$1"
  local value
  value="$(field_value "$label")"
  if [[ -z "$value" || "$value" == TODO* ]]; then
    return
  fi
  if [[ ! "$value" =~ ^https://[^[:space:]]+\.[^[:space:]]+$ ]]; then
    readiness_problems+=("$label must be an https:// URL")
  fi
}

app_name="$(field_value "App Name")"
support_url="$(field_value "Support URL")"
marketing_url="$(field_value "Marketing URL")"
privacy_policy_url="$(field_value "Privacy Policy URL")"
price_tier="$(field_value "Price Tier")"
pricing_target="$(field_value "Pricing Target")"
content_rights="$(field_value "Content Rights")"
keywords="$(field_value "Keywords")"
subtitle="$(field_value "Subtitle")"
promotional_text="$(field_value "Promotional Text")"
product_description="$(section_value "## Product Description" "## Privacy And Data")"
sku="$(field_value "SKU")"
copyright="$(field_value "Copyright")"
age_rating="$(field_value "Age Rating")"
age_rating_questionnaire="$(field_value "Age Rating Questionnaire")"
app_review_contact_name="$(field_value "App Review Contact Name")"
app_review_contact_email="$(field_value "App Review Contact Email")"
app_review_contact_phone="$(field_value "App Review Contact Phone")"
sign_in_required="$(field_value "Sign-in Required")"
demo_account="$(field_value "Demo Account")"
app_review_notes_text="$(field_value "App Review Notes Text")"

if [[ -z "$app_name" ]]; then
  readiness_problems+=("App Name is empty")
else
  app_name_chars=${#app_name}
  if [[ "$app_name_chars" -lt 2 ]]; then
    readiness_problems+=("App Name must be at least 2 characters")
  fi
  if [[ "$app_name_chars" -gt 30 ]]; then
    readiness_problems+=("App Name must be 30 characters or fewer")
  fi
fi

if [[ -z "$subtitle" ]]; then
  readiness_problems+=("Subtitle is empty")
else
  subtitle_chars=${#subtitle}
  if [[ "$subtitle_chars" -gt 30 ]]; then
    readiness_problems+=("Subtitle must be 30 characters or fewer")
  fi
fi

if [[ -z "$promotional_text" ]]; then
  readiness_problems+=("Promotional Text is empty")
else
  promotional_text_chars=${#promotional_text}
  if [[ "$promotional_text_chars" -gt 170 ]]; then
    readiness_problems+=("Promotional Text must be 170 characters or fewer")
  fi
fi

if [[ -z "$product_description" ]]; then
  readiness_problems+=("Product Description is empty")
else
  product_description_chars=${#product_description}
  if [[ "$product_description_chars" -gt 4000 ]]; then
    readiness_problems+=("Product Description must be 4000 characters or fewer")
  fi
fi

if [[ -z "$sku" ]]; then
  readiness_problems+=("SKU is empty")
elif [[ "$sku" == TODO* ]]; then
  readiness_problems+=("SKU is still TODO")
elif [[ ! "$sku" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  readiness_problems+=("SKU must use only letters, numbers, hyphens, periods, or underscores")
fi

if [[ -z "$copyright" ]]; then
  readiness_problems+=("Copyright is empty")
elif [[ "$copyright" == TODO* ]]; then
  readiness_problems+=("Copyright is still TODO")
elif [[ "$copyright" == Copyright* ]]; then
  readiness_problems+=("Copyright should omit the field label")
elif [[ ! "$copyright" =~ ^[0-9]{4}[[:space:]][^[:space:]].*[^[:space:]]$ ]]; then
  readiness_problems+=("Copyright must be a final App Store copyright value")
fi

if [[ -z "$age_rating" ]]; then
  readiness_problems+=("Age Rating is empty")
elif [[ "$age_rating" == TODO* ]]; then
  readiness_problems+=("Age Rating is still TODO")
elif [[ "$age_rating" == "Unrated" ]]; then
  readiness_problems+=("Age Rating must not be Unrated for App Store publishing")
elif [[ ! "$age_rating" =~ ^[0-9]{1,2}\+$ ]]; then
  readiness_problems+=("Age Rating must be a final generated App Store age rating")
fi

if [[ -z "$age_rating_questionnaire" ]]; then
  readiness_problems+=("Age Rating Questionnaire summary is empty")
elif [[ "$age_rating_questionnaire" == TODO* ]]; then
  readiness_problems+=("Age Rating Questionnaire summary is still TODO")
fi

if [[ -z "$content_rights" ]]; then
  readiness_problems+=("Content Rights is empty")
elif [[ "$content_rights" == TODO* ]]; then
  readiness_problems+=("Content Rights is still TODO")
else
  content_rights_lower="$(printf '%s' "$content_rights" | tr '[:upper:]' '[:lower:]')"
  if [[ "$content_rights_lower" != *"no third-party media"* || "$content_rights_lower" != *"bundled"* ]]; then
    readiness_problems+=("Content Rights must confirm no third-party media is bundled")
  fi
fi

if [[ -z "$app_review_contact_name" ]]; then
  readiness_problems+=("App Review Contact Name is empty")
elif [[ "$app_review_contact_name" == TODO* ]]; then
  readiness_problems+=("App Review Contact Name is still TODO")
fi

if [[ -z "$app_review_contact_email" ]]; then
  readiness_problems+=("App Review Contact Email is empty")
elif [[ "$app_review_contact_email" == TODO* ]]; then
  readiness_problems+=("App Review Contact Email is still TODO")
elif [[ ! "$app_review_contact_email" =~ ^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$ ]]; then
  readiness_problems+=("App Review Contact Email must be a valid email address")
fi

if [[ -z "$app_review_contact_phone" ]]; then
  readiness_problems+=("App Review Contact Phone is empty")
elif [[ "$app_review_contact_phone" == TODO* ]]; then
  readiness_problems+=("App Review Contact Phone is still TODO")
else
  phone_digits="$(printf '%s' "$app_review_contact_phone" | tr -cd '0-9')"
  if [[ "${#phone_digits}" -lt 7 ]]; then
    readiness_problems+=("App Review Contact Phone must include a phone number")
  fi
fi

if [[ -z "$sign_in_required" ]]; then
  readiness_problems+=("Sign-in Required is empty")
elif [[ "$sign_in_required" != "No" && "$sign_in_required" != "Yes" ]]; then
  readiness_problems+=("Sign-in Required must be Yes or No")
fi

if [[ "$sign_in_required" == "Yes" && ( -z "$demo_account" || "$demo_account" == "Not required"* || "$demo_account" == TODO* ) ]]; then
  readiness_problems+=("Demo Account is required when Sign-in Required is Yes")
fi

if [[ -z "$app_review_notes_text" ]]; then
  readiness_problems+=("App Review Notes Text is empty")
elif [[ "$app_review_notes_text" == TODO* ]]; then
  readiness_problems+=("App Review Notes Text is still TODO")
else
  app_review_notes_bytes=$(printf '%s' "$app_review_notes_text" | wc -c | tr -d '[:space:]')
  if [[ "$app_review_notes_bytes" -gt 4000 ]]; then
    readiness_problems+=("App Review Notes Text must be 4000 bytes or fewer")
  fi

  app_review_notes_lower="$(printf '%s' "$app_review_notes_text" | tr '[:upper:]' '[:lower:]')"
  if [[ "$app_review_notes_lower" != *"localhost"* ]]; then
    readiness_problems+=("App Review Notes Text must mention localhost trigger testing")
  fi
  if [[ "$app_review_notes_lower" != *"url scheme"* ]]; then
    readiness_problems+=("App Review Notes Text must mention URL scheme trigger testing")
  fi
  if [[ "$app_review_notes_lower" != *"transparent"* || "$app_review_notes_lower" != *"click-through"* ]]; then
    readiness_problems+=("App Review Notes Text must mention transparent click-through overlay behavior")
  fi
  if [[ "$app_review_notes_lower" != *"optional cli"* || "$app_review_notes_lower" != *"does not install"* ]]; then
    readiness_problems+=("App Review Notes Text must mention optional CLI install boundaries")
  fi
  if [[ "$app_review_notes_lower" != *"no account"* ]]; then
    readiness_problems+=("App Review Notes Text must mention no account requirement")
  fi
  if [[ "$app_review_notes_lower" != *"no analytics"* || "$app_review_notes_lower" != *"no telemetry"* ]]; then
    readiness_problems+=("App Review Notes Text must mention no analytics or telemetry")
  fi
  if [[ "$app_review_notes_lower" != *"no analytics"* ]]; then
    readiness_problems+=("App Review Notes Text must explicitly mention no analytics")
  fi
  if [[ "$app_review_notes_lower" != *"no telemetry"* ]]; then
    readiness_problems+=("App Review Notes Text must explicitly mention no telemetry")
  fi
fi

if [[ -z "$support_url" ]]; then
  readiness_problems+=("Support URL is empty")
elif [[ "$support_url" == TODO* ]]; then
  readiness_problems+=("Support URL is still TODO")
fi

if [[ -z "$marketing_url" ]]; then
  readiness_problems+=("Marketing URL is empty")
elif [[ "$marketing_url" == TODO* ]]; then
  readiness_problems+=("Marketing URL is still TODO")
fi

if [[ -z "$privacy_policy_url" ]]; then
  readiness_problems+=("Privacy Policy URL is empty")
elif [[ "$privacy_policy_url" == TODO* ]]; then
  readiness_problems+=("Privacy Policy URL is still TODO")
fi

if [[ -z "$price_tier" ]]; then
  readiness_problems+=("Price tier is empty")
elif [[ "$price_tier" == TODO* ]]; then
  readiness_problems+=("Price tier is still TODO")
fi

if [[ -z "$pricing_target" ]]; then
  readiness_problems+=("Pricing Target is empty")
elif [[ "$pricing_target" == TODO* ]]; then
  readiness_problems+=("Pricing Target is still TODO")
else
  pricing_target_lower="$(printf '%s' "$pricing_target" | tr '[:upper:]' '[:lower:]')"
  if [[ "$pricing_target" != *"USD 4.99"* || "$pricing_target_lower" != *"lifetime"* ]]; then
    readiness_problems+=("Pricing Target must confirm USD 4.99 lifetime purchase")
  fi
fi

if [[ -z "$keywords" ]]; then
  readiness_problems+=("Keywords are empty")
else
  keyword_bytes=$(printf '%s' "$keywords" | wc -c | tr -d '[:space:]')
  if [[ "$keyword_bytes" -gt 100 ]]; then
    readiness_problems+=("Keywords must be 100 bytes or fewer")
  fi
  if [[ "$keywords" =~ [[:space:]]$ ]]; then
    readiness_problems+=("Keywords must not end with whitespace")
  fi
  if [[ "$keywords" =~ (^,|,,|,$) ]]; then
    readiness_problems+=("Keywords must not contain empty comma-separated entries")
  fi
  if [[ "$keywords" =~ (^[[:space:]]|[[:space:]]$|,[[:space:]]|[[:space:]],) ]]; then
    readiness_problems+=("Keywords must not include leading or trailing spaces around comma-separated terms")
  fi
  lowercase_keywords="$(printf '%s' "$keywords" | tr '[:upper:]' '[:lower:]')"
  restricted_keyword_terms=("flyby" "cursor" "claude" "codex" "vs code" "visual studio code" "swiftui")
  for term in "${restricted_keyword_terms[@]}"; do
    if [[ "$lowercase_keywords" == *"$term"* ]]; then
      readiness_problems+=("Keywords must not include platform, framework, app, or company names")
      break
    fi
  done
fi

require_https_url_when_final "Support URL"
require_https_url_when_final "Marketing URL"
require_https_url_when_final "Privacy Policy URL"

if [[ -n "$price_tier" && "$price_tier" != TODO* && ! "$price_tier" =~ (Tier|Price[[:space:]]Point)[[:space:]]*[0-9A-Za-z] ]]; then
  readiness_problems+=("Price tier must be a final App Store price tier label")
fi

if [[ ${#structure_problems[@]} -gt 0 ]]; then
  echo "App Store submission metadata is structurally incomplete."
  for problem in "${structure_problems[@]}"; do
    echo "  - $problem"
  done
  exit 1
fi

if [[ ${#readiness_problems[@]} -gt 0 ]]; then
  echo "App Store submission metadata is not ready for submission."
  for problem in "${readiness_problems[@]}"; do
    echo "  - $problem"
  done

  if [[ "$STRICT" == true ]]; then
    exit 1
  fi

  exit 0
fi

echo "App Store submission metadata is ready for submission."
