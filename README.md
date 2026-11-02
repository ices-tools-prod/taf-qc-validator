# taf-qc-validator

A Docker-based validation service for running `qcTAF` quality checks and automated assessment pipeline execution for ICES Transparent Assessment Framework (TAF) repositories in GitHub Actions.

## Overview

This repository builds and publishes two Docker images to GitHub Container Registry (GHCR):

| Image | Path | Description | Packages |
|---|---|---|---|
| `ghcr.io/ices-taf-dev/taf-qc-validator` | `general-qc/` | General QC validator for Level 1/2 structure and metadata checks | `TAF`, `qcTAF`, `jsonlite` |
| `ghcr.io/ices-taf-dev/taf-cat3-qc` | `cat3-qc/` | Category 3 QC validator + code runner (runs `taf.boot()` & `TAF::source.all()`) | `TAF`, `qcTAF`, `jsonlite`, `cat3advice`, `dplyr`, `icesAdvice`, `officer`, `flextable` |

---

## 1. General QC (`taf-qc-validator`)

Runs `qcTAF` checks to verify repository structure, `DATA.bib`, `SOFTWARE.bib`, initial data declarations, and relative file paths without executing assessment scripts.

### Workflow Usage

Called as a reusable workflow in `.github/workflows/qc-validation.yml`:

```yaml
jobs:
  qc:
    uses: ices-tools-prod/taf-qc-validator/.github/workflows/qc-validation.yml@main
    with:
      image-tag: latest   # optional, defaults to 'latest'
```

### Outputs

- **GitHub Step Summary**: Pass/fail table of `qcTAF` checks.
- **JSON Metadata**: `<repo>_<timestamp>.json` written to workspace root (consumed by `taf-qc-dashboard`).

---

## 2. Category 3 QC & Runner (`taf-cat3-qc`)

Designed for ICES Category 3 (data-limited) stock assessment templates. Performs structural QC checks (`SOFTWARE.bib` is optional), unpacks data via `taf.boot()`, executes the full analysis pipeline via `TAF::source.all()` (`data.R`, `model.R`, `output.R`, `report.R`), and saves generated assessment artifacts.

### Workflow Usage

Called as a reusable workflow in `.github/workflows/taf-category3-qc.yml`:

```yaml
jobs:
  qc:
    uses: ices-tools-prod/taf-qc-validator/.github/workflows/taf-category3-qc.yml@main
    with:
      image-tag: latest                # optional, defaults to 'latest'
      upload-artifacts: true           # optional, defaults to true
      artifact-name: taf-artifacts     # optional, defaults to 'taf-category3-artifacts'
```

### Generated Artifacts Uploaded

- `boot/data/` (unpacked data from `taf.boot()`)
- `data/` (processed data tables)
- `model/` (model output objects, e.g. `model_rfb.RData`)
- `output/` (advice tables, e.g. `rfb_advice_table.csv`)
- `report/` (plots, Word advice sheets `.docx`)
- Metadata JSON & `summary.md`

---

## Local Execution

### Running Category 3 QC with Docker

```bash
docker run --rm \
  -v "$(pwd):/repo" \
  -e GITHUB_REPOSITORY="ices-taf/2026_my_stock_assessment" \
  -e GITHUB_SHA="$(git rev-parse HEAD)" \
  -e GITHUB_STEP_SUMMARY="/repo/summary.md" \
  ghcr.io/ices-taf-dev/taf-cat3-qc:latest \
  /repo
```

### Running General QC with Docker

```bash
docker run --rm \
  -v "$(pwd):/repo" \
  -e GITHUB_REPOSITORY="ices-taf/2026_my_stock_assessment" \
  -e GITHUB_SHA="$(git rev-parse HEAD)" \
  -e GITHUB_STEP_SUMMARY="/repo/summary.md" \
  ghcr.io/ices-taf-dev/taf-qc-validator:latest \
  /repo
```

## Environment variables

Both validators read these (set by the reusable workflows) and record them in the metadata JSON: `GITHUB_REPOSITORY`, `GITHUB_SHA`, `GITHUB_RUN_ID`, `IS_PRIVATE`, `UPDATED_AT`, `QC_HASH`, plus `GITHUB_STEP_SUMMARY` for the step summary. The JSON file is written to the analysis directory as `<repo>_<timestamp>[_<run id>].json`.

## Testing

`tests/test-local-cat3.sh [TARGET_REPO] [ARCHIVE_DIR]` builds the Category 3 image and runs it against a local TAF repository (default `../category3-taf-template`). It requires Docker and `jq`, and asserts on the generated JSON.
