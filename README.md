# taf-qc-validator

A Docker-based validation service for running `qcTAF` quality checks against TAF repositories in GitHub Actions.

## Purpose

This repository builds and publishes a Docker image containing:

- R
- TAF
- qcTAF
- Validation scripts

The image is intended to be used by reusable GitHub workflows to validate repositories without requiring each repository to maintain its own Dockerfile or R environment.

## How it works

1. A repository is checked out by GitHub Actions.
2. The validator container is started.
3. The checked-out repository is mounted into the container.
4. `qcTAF` checks are executed against the repository.
5. Results are reported in the workflow logs and GitHub Actions summary.
6. The workflow fails if any required checks fail.

## Image

Published to GitHub Container Registry (GHCR):

```text
ghcr.io/ices-tools-prod/taf-qc-validator
``
