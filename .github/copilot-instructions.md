# Repository guidance

## Purpose

This repository builds two Docker-based validators for ICES TAF repositories:

- `general-qc/`: static structural and metadata QC with `qcTAF::qc()`. It does not execute assessment scripts.
- `cat3-qc/`: Category 3 structural QC plus `taf.boot(clean = TRUE)` and `TAF::source.all()` pipeline execution.

The reusable GitHub Actions workflows run these containers against a mounted TAF workspace. The container entry points are R scripts, while Dockerfiles define the R runtime and installed packages.

## Build and run

Build the two images locally:

```bash
docker build -t taf-qc-validator:local -f general-qc/Dockerfile general-qc
docker build -t taf-cat3-qc:local -f cat3-qc/Dockerfile cat3-qc
```

Run either validator against a TAF repository mounted at `/repo`:

```bash
docker run --rm \
  -v "$(pwd):/repo" \
  -e GITHUB_REPOSITORY="ices-taf/stock_assessment" \
  -e GITHUB_SHA="$(git rev-parse HEAD)" \
  -e GITHUB_STEP_SUMMARY="/repo/summary.md" \
  taf-qc-validator:local /repo

docker run --rm \
  -v "$(pwd):/repo" \
  -e GITHUB_REPOSITORY="ices-taf/stock_assessment" \
  -e GITHUB_SHA="$(git rev-parse HEAD)" \
  -e GITHUB_STEP_SUMMARY="/repo/summary.md" \
  taf-cat3-qc:local /repo
```

The README documents the same invocations using published GHCR images. The container exit status is significant: it is used by the reusable workflows to set their `passed` output and fail the calling job.

## Tests

There is one repository test runner: `tests/test-local-cat3.sh`. It requires Docker and `jq`, builds `taf-cat3-qc:local`, cleans generated artifacts in the target repository, runs the container, and verifies the summary, JSON metadata, and artifact directories.

Run against the default sibling repository:

```bash
./tests/test-local-cat3.sh
```

Run against one specific repository and optionally choose an archive destination:

```bash
./tests/test-local-cat3.sh /path/to/category3-repo /path/to/archive
```

The test archives `boot/data`, `data`, `model`, `output`, `report`, `summary.md`, and metadata JSON into a tarball in the archive destination.

There is no separate R unit-test framework or lint command in this repository.

## Architecture

- `general-qc/validate.R`
  - Accepts the mounted analysis directory as its first argument, defaulting to `.`.
  - Runs `qcTAF::qc(analysis)`.
  - Separates required failures from advisory/optional check failures.
  - Writes a GitHub Actions Markdown summary and metadata JSON.
- `cat3-qc/quality-check.R`
  - Runs a named set of `qcTAF` check functions directly because it needs a separate required/optional policy.
  - Executes `taf.boot(clean = TRUE)` and `source.all()` only if required QC checks pass.
  - Converts script statuses and pipeline errors into a successful/failed overall result.
  - Writes the same classes of summary and metadata outputs plus execution and generated-artifact status.
- `.github/workflows/qc-validation.yml`: reusable workflow for static/general validation.
- `.github/workflows/taf-category3-qc.yml`: reusable Category 3 workflow; mounts the workspace, calculates `QC_HASH`, uploads generated artifacts, and can optionally upload to Azure.
- `.github/workflows/ghcr-automated-publish.yml`: builds and publishes both images to GHCR on relevant `main` pushes or through manual dispatch.

The container working directory is `/validator`; the target TAF repository is mounted separately at `/repo`. R scripts receive `/repo` as the trailing command argument and write generated or metadata files back into that mounted repository.

## Repository-specific conventions

- Keep the general validator static: do not add `taf.boot()` or assessment pipeline execution to `general-qc/validate.R`.
- `SOFTWARE.bib` checks are intentionally advisory in the general validator and optional in the Category 3 custom check set.
- Any new Category 3 QC check must be added to `qc_tests` and classified by the existing required/optional logic. Non-logical or `NA` script statuses count as failures.
- Preserve metadata JSON output in `<repo-safe-name>_<timestamp>[_<run-id>].json`. `/` is replaced with `_` in `GITHUB_REPOSITORY`; if the environment variable is empty, use the analysis directory basename.
- Both R entry points read these GitHub/environment values: `GITHUB_REPOSITORY`, `GITHUB_SHA`, `GITHUB_RUN_ID`, `IS_PRIVATE`, `UPDATED_AT`, `QC_HASH`, and `GITHUB_STEP_SUMMARY`.
- Use `AUTO_UNBOX`/`write_json(pretty = TRUE, auto_unbox = TRUE)` style when extending JSON metadata.
- A TAF pipeline writes output into `boot/data/`, `data/`, `model/`, `output/`, and `report/`; workflow artifact uploads and local tests depend on these paths.
- Docker images target R 4.5.2. Package installation must verify every requested package is present and fail the Docker build on missing packages.
- Both Docker contexts contain only their validator dependencies: build from `general-qc` or `cat3-qc`, not the repository root, and keep their entry points as `Rscript /validator/<script>.R`.
- `taf-runner/` is the additive general TAF execution image. Keep its bootstrap, dependency, pipeline, and result-copy responsibilities separate and keep its entry point as `Rscript /runner/run.R`.
- The `taf-docker-runner.yml` supports both `workflow_call` and remote `workflow_dispatch`; dispatch targets must be listed in the trusted `TAF_RUNNER_ALLOWED_REPOSITORIES` repository variable.
- The runner workflow requires `contents: write` and publishes only the checked-out target repository's changes to `taf-docker-results`; do not pass its GitHub App token into Docker or push the source branch.
