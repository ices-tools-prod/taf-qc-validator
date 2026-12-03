# taf-qc-validator

A Docker-based validation service for running `qcTAF` quality checks and automated assessment pipeline execution for ICES Transparent Assessment Framework (TAF) repositories in GitHub Actions.

## Overview

This repository builds and publishes two Docker images to GitHub Container Registry (GHCR):

| Image | Path | Description | Packages |
|---|---|---|---|
| `ghcr.io/ices-taf-dev/taf-qc-validator` | `general-qc/` | General QC validator for Level 1/2 structure and metadata checks | `TAF`, `qcTAF`, `jsonlite` |
| `ghcr.io/ices-taf-dev/taf-cat3-qc` | `cat3-qc/` | Category 3 QC validator + code runner (runs `taf.boot()` & `TAF::source.all()`) | `TAF`, `qcTAF`, `jsonlite`, `cat3advice`, `dplyr`, `icesAdvice`, `officer`, `flextable` |

---

## QC and TAF run (`run-qc-and-taf.yml`)

The reusable workflow used by the TAF templates. It runs, in order:

1. **Pre-run QC** (`taf-qc-validator` image): `qcTAF::qc.validate(profile = "pre-run")`, the static checks of the repository.
2. **TAF run** (`taf-docker-runner` image): installs any R packages the scripts use that are not in the image (`TAF::install.deps()`), then runs `taf.boot()` and `source.all()`. Packages declared in `SOFTWARE.bib` are installed by `taf.boot()`.
3. **Post-run QC** (`taf-qc-validator` image): `qcTAF::qc.validate(profile = "post-run")`, which also checks that the `DATA.bib` and `SOFTWARE.bib` entries were processed.
4. **Results**: commits the generated files to the `taf-docker-results` branch.

```yaml
jobs:
  qc-and-taf:
    permissions:
      contents: write
    uses: ices-tools-prod/taf-qc-validator/.github/workflows/run-qc-and-taf.yml@main
    with:
      qc-tag: latest        # optional, image tag or SHA
      runner-tag: latest    # optional, image tag or SHA
```

`general-qc/validate.R` takes the analysis directory and the profile
(`pre-run`, the default, or `post-run`). In both profiles, a failed optional
check is a warning, not a failure; see `qcTAF::qc.checks()`.

Both images need TAF >= 4.4.0 and qcTAF >= 1.0.0, and the image builds stop
if older versions are installed.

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

### TAF Docker Runner

The `.github/workflows/taf-docker-runner.yml` workflow can be called by another
workflow or manually dispatched to run an approved target repository. When called
reusably, it checks out the calling repository/ref, runs its TAF pipeline, copies
generated TAF directories into `taf-results/`, and publishes the changed repository
state to `taf-docker-results` in that same repository.

```yaml
name: Run TAF

on:
  workflow_dispatch:

jobs:
  run-taf:
    uses: ices-tools-prod/taf-qc-validator/.github/workflows/taf-docker-runner.yml@main
    permissions:
      contents: write
    with:
      image-tag: latest
      results-branch: taf-docker-results
      # Optional; defaults to the ref that triggered this workflow.
      # ref: main
```

The runner repository must allow the caller to use its reusable workflows. The
`ref` input is optional; without it, the workflow uses the ref that triggered the
caller. No `target-repository` input is needed for this path—the calling repository
is the target.

#### Remote dispatch setup

Configure these values in the runner repository:

- Repository variable `TAF_RUNNER_ALLOWED_REPOSITORIES`: comma-separated exact
  `owner/repo` names, such as `ices-tools-prod/stock-one,ices-tools-prod/stock-two`.
  Targets must have the same owner as the runner repository.
- Repository secrets `TAF_RUNNER_APP_ID` and `TAF_RUNNER_APP_PRIVATE_KEY`: credentials
  for a GitHub App installed only on the approved target repositories. Grant it
  `Contents: Read and write`; the workflow creates a token scoped to only the
  selected repository. These credentials are used by Actions and are never passed
  to the runner container or stored in the checked-out target's Git configuration.

The web application's **backend** needs an installation token for an App with
`Actions: Write` on the runner repository. Use the `workflow_dispatch` REST API;
keep that token out of browser code. Set `ref` to the branch containing this
workflow, and pass the target details as inputs:

```http
POST /repos/ices-tools-prod/taf-qc-validator/actions/workflows/taf-docker-runner.yml/dispatches
Authorization: Bearer <backend-only-token>
Accept: application/vnd.github+json
X-GitHub-Api-Version: 2022-11-28
Content-Type: application/json

{
  "ref": "main",
  "inputs": {
    "target-repository": "ices-tools-prod/stock-one",
    "target-ref": "main",
    "request-id": "web-req-123"
  }
}
```

`target-ref` and `request-id` are optional; an omitted target ref runs the target
repository's default branch. The dispatch API responds with `204` and does not
return a run ID. To correlate the run, include a unique `request-id`, then poll
`GET /repos/ices-tools-prod/taf-qc-validator/actions/workflows/taf-docker-runner.yml/runs?event=workflow_dispatch&per_page=100`
with an App token that has `Actions: Read`; match the ID in the run's
`display_title` (`run-name`) and read its `status`, `conclusion`, and `html_url`.
The run summary also reports the selected repository, checked-out commit, and
request ID. The workflow retains its `workflow_call` interface for existing callers.
