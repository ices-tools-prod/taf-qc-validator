#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if ! command -v docker >/dev/null 2>&1; then
  echo "Error: Docker is required."
  exit 1
fi

docker build -t taf-docker-runner:test -f "$REPO_ROOT/taf-runner/Dockerfile" "$REPO_ROOT/taf-runner"

docker run --rm \
  --entrypoint Rscript \
  taf-docker-runner:test \
  -e 'pkgs <- c("TAF", "qcTAF", "jsonlite", "cat3advice", "dplyr", "icesAdvice", "officer", "flextable", "FLCore", "FLAssess", "FLXSA", "TMB", "msy", "ggplot2", "viridis"); missing <- pkgs[!pkgs %in% installed.packages()[, "Package"]]; if (length(missing) > 0) stop("Missing runner packages: ", paste(missing, collapse = ", ")); cat("Runner package smoke test passed\n")'

TMP_REPO="$(mktemp -d)"
trap 'rm -rf "$TMP_REPO"' EXIT
mkdir -p "$TMP_REPO/boot/data" "$TMP_REPO/data" "$TMP_REPO/report"
printf '@not-a-valid-entry\n' > "$TMP_REPO/boot/DATA.bib"
cat > "$TMP_REPO/boot/SOFTWARE.bib" <<'EOF'
@Manual{FLCore,
  title = {FLCore},
}
@Manual{DefinitelyNotAnRPackage,
  title = {A software citation that is not an R package},
}
EOF
touch "$TMP_REPO/boot/initial"
printf 'boot data\n' > "$TMP_REPO/boot/data/input.csv"
printf 'data\n' > "$TMP_REPO/data/input.csv"
printf 'report\n' > "$TMP_REPO/report/input.txt"

set +e
TEST_LOG="$(mktemp)"
docker run --rm --user "$(id -u):$(id -g)" \
  -v "$TMP_REPO:/repo" \
  -e GITHUB_REPOSITORY=ices-tools-prod/taf-runner-smoke \
  -e GITHUB_RUN_ID=smoke \
  taf-docker-runner:test /repo >"$TEST_LOG" 2>&1
RUNNER_STATUS=$?
set -e

if [[ "$RUNNER_STATUS" -eq 0 ]]; then
  echo "Error: runner unexpectedly passed with an invalid DATA.bib."
  cat "$TEST_LOG"
  rm -f "$TEST_LOG"
  exit 1
fi

shopt -s nullglob
METADATA_FILES=("$TMP_REPO"/ices-tools-prod_taf-runner-smoke_*_smoke.json)
if [[ "${#METADATA_FILES[@]}" -ne 1 ]]; then
  echo "Error: runner did not write metadata to the repository root."
  cat "$TEST_LOG"
  rm -f "$TEST_LOG"
  exit 1
fi
METADATA_FILE="${METADATA_FILES[0]}"

if [[ ! -f "$TMP_REPO/taf-results/$(basename "$METADATA_FILE")" ]] ||
  [[ ! -f "$TMP_REPO/taf-results/data/input.csv" ]] ||
  [[ ! -f "$TMP_REPO/taf-results/report/input.txt" ]]; then
  echo "Error: runner did not collect results and metadata into taf-results/."
  cat "$TEST_LOG"
  rm -f "$TEST_LOG"
  exit 1
fi

jq -e '.passed == false and
  (.collected_directories | index("data") != null and index("report") != null) and
  (.dependencies.requested | index("FLCore") != null and index("DefinitelyNotAnRPackage") == null)' \
  "$TMP_REPO/taf-results/$(basename "$METADATA_FILE")" >/dev/null

rm -f "$TEST_LOG"
echo "Runner package, entry-point, metadata, and result collection smoke tests passed."
