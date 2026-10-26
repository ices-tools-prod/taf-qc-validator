#!/usr/bin/env bash
#
# Local test runner for taf-cat3-qc container against a Category 3 TAF repository
# Usage: ./tests/test-local-cat3.sh [PATH_TO_TARGET_REPO] [ARCHIVE_DIR]
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TARGET_DIR="${1:-$REPO_ROOT/../category3-taf-template}"
ARCHIVE_DIR="${2:-$(pwd)}"

if [[ ! -d "$TARGET_DIR" ]]; then
  echo "Error: Target directory does not exist: $TARGET_DIR"
  exit 1
fi

TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"
ARCHIVE_DIR="$(cd "$ARCHIVE_DIR" && pwd)"

echo "=== Testing taf-cat3-qc locally ==="
echo "Validator source: $REPO_ROOT"
echo "Target analysis:  $TARGET_DIR"
echo "Archive destination: $ARCHIVE_DIR"

# Detect Docker binary (WSL vs native Linux)
if command -v docker >/dev/null 2>&1 && docker ps >/dev/null 2>&1; then
  DOCKER_BIN="docker"
  MOUNT_PATH="$TARGET_DIR"
elif [[ -x "/mnt/c/Program Files/Docker/Docker/resources/bin/docker.exe" ]]; then
  DOCKER_BIN="/mnt/c/Program Files/Docker/Docker/resources/bin/docker.exe"
  MOUNT_PATH="$(wslpath -w "$TARGET_DIR")"
elif command -v docker.exe >/dev/null 2>&1; then
  DOCKER_BIN="docker.exe"
  MOUNT_PATH="$(wslpath -w "$TARGET_DIR")"
else
  echo "Error: Docker not found or Docker daemon not running."
  exit 1
fi

echo "Using Docker: $DOCKER_BIN"

# 1. Build Docker image
echo ""
echo "--- 1. Building taf-cat3-qc:local ---"
"$DOCKER_BIN" build -t taf-cat3-qc:local -f "$REPO_ROOT/cat3-qc/Dockerfile" "$REPO_ROOT/cat3-qc"

# 2. Clean previous artifacts in target directory
echo ""
echo "--- 2. Cleaning previous artifacts in target repo ---"
"$DOCKER_BIN" run --rm \
  -v "${MOUNT_PATH}:/repo" \
  --entrypoint sh taf-cat3-qc:local \
  -c "rm -rf /repo/boot/data /repo/data /repo/model /repo/output /repo/report /repo/summary.md /repo/*.json" || true

# 3. Run validation container
echo ""
echo "--- 3. Running taf-cat3-qc container ---"
EXIT_CODE=0
"$DOCKER_BIN" run --rm \
  -v "${MOUNT_PATH}:/repo" \
  -e GITHUB_REPOSITORY="ices-taf-dev/Category3_taf_template" \
  -e GITHUB_SHA="local-test" \
  -e GITHUB_STEP_SUMMARY="/repo/summary.md" \
  taf-cat3-qc:local /repo || EXIT_CODE=$?

# 4. Verify results
echo ""
echo "--- 4. Verifying Test Results ---"
echo "Container exit code: $EXIT_CODE"

if [[ "$EXIT_CODE" -ne 0 ]]; then
  echo "FAIL: Container exited with non-zero code $EXIT_CODE"
  exit 1
fi

# Verify summary
if [[ -f "$TARGET_DIR/summary.md" ]]; then
  echo "PASS: summary.md exists ($(wc -l < "$TARGET_DIR/summary.md") lines)"
else
  echo "FAIL: summary.md was not generated"
  exit 1
fi

# Verify JSON metadata
JSON_COUNT=$(find "$TARGET_DIR" -maxdepth 1 -name "*.json" | wc -l)
if [[ "$JSON_COUNT" -gt 0 ]]; then
  LATEST_JSON=$(find "$TARGET_DIR" -maxdepth 1 -name "*.json" | head -1)
  echo "PASS: Metadata JSON exists: $(basename "$LATEST_JSON")"
  PASSED=$(grep -o '"passed": [a-z]*' "$LATEST_JSON" | head -1)
  RUNS=$(grep -o '"runs": [a-z]*' "$LATEST_JSON" | head -1)
  echo "      Status: $PASSED, $RUNS"
else
  echo "FAIL: No metadata JSON was generated"
  exit 1
fi

# Verify generated artifacts
MISSING_DIRS=0
for d in boot/data data model output report; do
  if [[ -d "$TARGET_DIR/$d" ]]; then
    COUNT=$(find "$TARGET_DIR/$d" -type f | wc -l)
    echo "PASS: Artifact directory '$d' generated ($COUNT files)"
  else
    echo "FAIL: Missing artifact directory '$d'"
    MISSING_DIRS=$((MISSING_DIRS + 1))
  fi
done

if [[ "$MISSING_DIRS" -gt 0 ]]; then
  echo "FAIL: Some artifact directories were not generated"
  exit 1
fi

# 5. Archive results to target archive directory (current working directory by default)
echo ""
echo "--- 5. Archiving Results to Current Directory ---"
TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)
REPO_NAME=$(basename "$TARGET_DIR")
ARCHIVE_NAME="taf-artifacts_${REPO_NAME}_${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="$ARCHIVE_DIR/$ARCHIVE_NAME"

JSON_FILES=$(cd "$TARGET_DIR" && ls *.json 2>/dev/null || true)

tar -czf "$ARCHIVE_PATH" -C "$TARGET_DIR" \
  boot/data \
  data \
  model \
  output \
  report \
  summary.md \
  $JSON_FILES

echo "PASS: Results archived to: $ARCHIVE_PATH"
echo "      Archive size: $(du -h "$ARCHIVE_PATH" | cut -f1)"

echo ""
echo "=== ALL TESTS PASSED SUCCESSFULLY! ==="
exit 0
