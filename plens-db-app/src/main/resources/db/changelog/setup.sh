#!/usr/bin/env bash
set -euo pipefail

CHANGELOG_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
RESOURCE_DIR="$(cd -- "$CHANGELOG_DIR/../.." && pwd)"
DEFAULT_SOURCE="$RESOURCE_DIR/V1__init_schema.sql"
DEFAULT_OUTPUT="$CHANGELOG_DIR/plens"

usage() {
  printf 'Usage: %s [source-sql [output-root]]\n' "${0##*/}" >&2
}

if (( $# > 2 )); then
  usage
  exit 2
fi

SOURCE_SQL="${1:-$DEFAULT_SOURCE}"
OUTPUT_ROOT="${2:-$DEFAULT_OUTPUT}"

if [[ ! -f "$SOURCE_SQL" ]]; then
  printf 'Source SQL file not found: %s\n' "$SOURCE_SQL" >&2
  exit 1
fi

required_markers=(
  '-- 1. Users, sign-in, consent'
  '-- 2. Advisor–client access'
  '-- 3. Instruments, themes, indexes, prices'
  '-- 4. Portfolios, holdings, transactions, lots'
  '-- 5. Uploads and parsing'
  '-- 6. Projections and goals'
  '-- 7. Deep Lens'
  '-- 8. Advisor workspace: suggestions, notes, alerts'
  '-- 9. Activity log (append-only)'
  '-- 10. Notifications'
  '-- 11. Background jobs'
  '-- 12. Settings and account requests'
  '-- Seed reference data'
)

for marker in "${required_markers[@]}"; do
  if ! grep -Fq -- "$marker" "$SOURCE_SQL"; then
    printf 'Expected section marker not found in %s: %s\n' "$SOURCE_SQL" "$marker" >&2
    exit 1
  fi
done

mkdir -p \
  "$OUTPUT_ROOT/extensions" \
  "$OUTPUT_ROOT/functions" \
  "$OUTPUT_ROOT/tables" \
  "$OUTPUT_ROOT/seed-data"

# Keep each PL/pgSQL function in its own unsplit Liquibase changeset.
awk -v output_root="$OUTPUT_ROOT" '
function write_header(path, change_id) {
  printf "--liquibase formatted sql\n--changeset portfolio-lens:%s splitStatements:false\n", change_id > path
}
{
  if (in_function) {
    print >> output_path
    if ($0 ~ /^[[:space:]]*END[[:space:]]+\$\$;[[:space:]]*$/) {
      close(output_path)
      in_function = 0
      function_count++
    }
    next
  }

  if ($0 ~ /^CREATE OR REPLACE FUNCTION /) {
    function_name = $5
    sub(/\(.*/, "", function_name)

    if (function_name == "set_updated_at") {
      output_path = output_root "/functions/002_set_updated_at.sql"
      change_id = "002_set_updated_at"
    } else if (function_name == "forbid_audit_change") {
      output_path = output_root "/functions/003_forbid_audit_change.sql"
      change_id = "003_forbid_audit_change"
    } else if (function_name == "guard_suggestion_update") {
      output_path = output_root "/functions/004_guard_suggestion_update.sql"
      change_id = "004_guard_suggestion_update"
    } else {
      printf "Unsupported function in source SQL: %s\n", function_name > "/dev/stderr"
      failed = 1
      exit 1
    }

    write_header(output_path, change_id)
    if (pending_comments != "") {
      printf "%s", pending_comments >> output_path
    }
    pending_comments = ""
    print >> output_path
    in_function = 1
    next
  }

  if ($0 ~ /^[[:space:]]*--/ || $0 ~ /^[[:space:]]*$/) {
    pending_comments = pending_comments $0 "\n"
  } else {
    pending_comments = ""
  }
}
END {
  if (failed || in_function || function_count != 3) {
    printf "Expected three complete supported functions; found %d.\n", function_count > "/dev/stderr"
    exit 1
  }
}
' "$SOURCE_SQL"

# Split the remaining SQL at its documented domain boundaries. The source
# order is retained so tables and their dependencies are created in sequence.
awk -v output_root="$OUTPUT_ROOT" '
function start_file(file_name, change_id) {
  if (current_path != "") {
    close(current_path)
  }
  current_path = output_root "/" file_name
  printf "--liquibase formatted sql\n--changeset portfolio-lens:%s splitStatements:true\n", change_id > current_path
}
{
  if ($0 ~ /^-- 1\. Users, sign-in, consent/) {
    start_file("tables/005_users_signin_consent.sql", "005_users_signin_consent")
    seen["users"] = 1
  } else if ($0 ~ /^-- 2\. Advisor–client access/) {
    start_file("tables/006_advisor_client_access.sql", "006_advisor_client_access")
    seen["advisor_access"] = 1
  } else if ($0 ~ /^-- 3\. Instruments, themes, indexes, prices/) {
    start_file("tables/007_instruments_themes_prices.sql", "007_instruments_themes_prices")
    seen["instruments"] = 1
  } else if ($0 ~ /^-- 4\. Portfolios, holdings, transactions, lots/) {
    start_file("tables/008_portfolios_holdings_transactions.sql", "008_portfolios_holdings_transactions")
    seen["portfolios"] = 1
  } else if ($0 ~ /^-- 5\. Uploads and parsing/) {
    start_file("tables/009_uploads_and_parsing.sql", "009_uploads_and_parsing")
    seen["uploads"] = 1
  } else if ($0 ~ /^-- 6\. Projections and goals/) {
    start_file("tables/010_projections_and_goals.sql", "010_projections_and_goals")
    seen["projections"] = 1
  } else if ($0 ~ /^-- 7\. Deep Lens/) {
    start_file("tables/011_deep_lens.sql", "011_deep_lens")
    seen["deep_lens"] = 1
  } else if ($0 ~ /^-- 8\. Advisor workspace: suggestions, notes, alerts/) {
    start_file("tables/012_advisor_workspace.sql", "012_advisor_workspace")
    seen["advisor_workspace"] = 1
  } else if ($0 ~ /^-- 9\. Activity log \(append-only\)/) {
    start_file("tables/013_activity_log.sql", "013_activity_log")
    seen["activity_log"] = 1
  } else if ($0 ~ /^-- 10\. Notifications/) {
    start_file("tables/014_notifications.sql", "014_notifications")
    seen["notifications"] = 1
  } else if ($0 ~ /^-- 11\. Background jobs/) {
    start_file("tables/015_background_jobs.sql", "015_background_jobs")
    seen["background_jobs"] = 1
  } else if ($0 ~ /^-- 12\. Settings and account requests/) {
    start_file("tables/016_settings_account_requests.sql", "016_settings_account_requests")
    seen["settings"] = 1
  } else if ($0 ~ /^-- Seed reference data/) {
    start_file("seed-data/017_reference_data.sql", "017_reference_data")
    seen["seed_data"] = 1
  }

  if (in_function) {
    if ($0 ~ /^[[:space:]]*END[[:space:]]+\$\$;[[:space:]]*$/) {
      in_function = 0
    }
    next
  }

  if ($0 ~ /^CREATE OR REPLACE FUNCTION /) {
    in_function = 1
    next
  }

  if (current_path == "") {
    start_file("extensions/001_extensions.sql", "001_extensions")
  }
  print >> current_path
}
END {
  if (current_path != "") {
    close(current_path)
  }

  required["users"] = 1
  required["advisor_access"] = 1
  required["instruments"] = 1
  required["portfolios"] = 1
  required["uploads"] = 1
  required["projections"] = 1
  required["deep_lens"] = 1
  required["advisor_workspace"] = 1
  required["activity_log"] = 1
  required["notifications"] = 1
  required["background_jobs"] = 1
  required["settings"] = 1
  required["seed_data"] = 1

  for (section in required) {
    if (!seen[section]) {
      printf "Did not split expected section: %s\n", section > "/dev/stderr"
      failed = 1
    }
  }
  if (failed) {
    exit 1
  }
}
' "$SOURCE_SQL"

printf 'Split %s into numbered Liquibase SQL files under %s\n' "$SOURCE_SQL" "$OUTPUT_ROOT"
