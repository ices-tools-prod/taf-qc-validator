#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VALIDATOR="$SCRIPT_DIR/../taf-runner/validate-dispatch.sh"
OUTPUT_FILE="$(mktemp)"
trap 'rm -f "$OUTPUT_FILE"' EXIT

export GITHUB_OUTPUT="$OUTPUT_FILE"
ALLOWED="ices-tools-prod/stock-one, ices-tools-prod/stock-two"

bash "$VALIDATOR" "ICES-TOOLS-PROD/stock-one" "feature/test" "request-123" "$ALLOWED" "ices-tools-prod"
grep -Fxq "repository=ICES-TOOLS-PROD/stock-one" "$OUTPUT_FILE"
grep -Fxq "repository_name=stock-one" "$OUTPUT_FILE"

expect_failure() {
  : > "$OUTPUT_FILE"
  if bash "$VALIDATOR" "$1" "$2" "$3" "$ALLOWED" "ices-tools-prod" >/dev/null 2>&1; then
    echo "Expected dispatch input to be rejected: $1 / $2 / $3" >&2
    exit 1
  fi
}

expect_failure "ices-tools-prod/stock/one" "" ""
expect_failure "ices-tools-prod/not-approved" "" ""
expect_failure "other-owner/stock-one" "" ""
expect_failure "ices-tools-prod/stock-one" "invalid ref" ""
expect_failure "ices-tools-prod/stock-one" "" "bad/request"

echo "TAF dispatch input validation tests passed."
