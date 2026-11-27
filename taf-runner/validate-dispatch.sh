#!/usr/bin/env bash

set -euo pipefail

target_repository="${1:-}"
target_ref="${2:-}"
request_id="${3:-}"
allowed_repositories="${4:-}"
runner_owner="${5:-}"

if [[ ! "$target_repository" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
  echo "Invalid target repository; expected owner/repo." >&2
  exit 1
fi

target_owner="${target_repository%%/*}"
repository_name="${target_repository#*/}"
if [[ "${target_owner,,}" != "${runner_owner,,}" ]]; then
  echo "Target repository owner must match the runner repository owner." >&2
  exit 1
fi

allowed=false
IFS=',' read -r -a allowed_entries <<< "$allowed_repositories"
for entry in "${allowed_entries[@]}"; do
  entry="$(printf '%s' "$entry" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
  if [[ "${entry,,}" == "${target_repository,,}" ]]; then
    allowed=true
    break
  fi
done
if [[ "$allowed" != true ]]; then
  echo "Target repository is not in TAF_RUNNER_ALLOWED_REPOSITORIES." >&2
  exit 1
fi

if [[ -n "$target_ref" ]] && ! git check-ref-format "$target_ref" >/dev/null; then
  echo "Invalid target ref." >&2
  exit 1
fi

if [[ -n "$request_id" ]]; then
  if [[ ${#request_id} -gt 80 || ! "$request_id" =~ ^[A-Za-z0-9._-]+$ ]]; then
    echo "Request ID must be at most 80 characters and contain only letters, digits, dot, underscore, or hyphen." >&2
    exit 1
  fi
fi

if [[ -z "${GITHUB_OUTPUT:-}" ]]; then
  echo "GITHUB_OUTPUT must be set." >&2
  exit 1
fi

{
  echo "repository=$target_repository"
  echo "repository_name=$repository_name"
} >> "$GITHUB_OUTPUT"
