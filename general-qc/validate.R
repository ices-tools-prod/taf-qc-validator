library(qcTAF)
library(jsonlite)

args <- commandArgs(trailingOnly = TRUE)
analysis <- if (length(args) > 0) args[1] else "."

cat("Validating analysis at:", analysis, "\n\n")

## ---------------------------------------------------------------------------
## QC checks
## ---------------------------------------------------------------------------

qc_custom <- function(analysis = ".") {

  tests <- c(
    "dir.exists",
    "qc.boot.exists",
    "qc.data.bib.exists",
    "qc.data.bib.valid",
    "qc.data.declared",
    "qc.software.bib.exists",
    "qc.software.bib.valid",
    "qc.software.declared",
    "qc.initial.data",
    "qc.any.scripts.exist",
    "qc.all.scripts.exist",
    "qc.only.relative.paths"
  )

  sapply(tests, function(x) get(x)(analysis))
}

results <- qc_custom(analysis)
print(results)

## Sanitise: replace any NA with FALSE so JSON never contains null
results[is.na(results)] <- FALSE

failed_checks <- names(results)[!results]
passed_checks <- names(results)[results]

## ---------------------------------------------------------------------------
## Package versions
## ---------------------------------------------------------------------------

taf_version   <- as.character(packageVersion("TAF"))
qctaf_version <- as.character(packageVersion("qcTAF"))

## ---------------------------------------------------------------------------
## GitHub Actions step summary
## ---------------------------------------------------------------------------

summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")

if (nzchar(summary_file)) {

  cat("# QC Validation Results\n\n", file = summary_file)

  cat(
    sprintf(
      "**TAF Version:** %s\n\n**qcTAF Version:** %s\n\n",
      taf_version,
      qctaf_version
    ),
    file   = summary_file,
    append = TRUE
  )

  for (i in seq_along(results)) {
    status <- if (results[i]) "\u2705 Pass" else "\u274C Fail"
    cat(
      sprintf("- %s : %s\n", names(results)[i], status),
      file   = summary_file,
      append = TRUE
    )
  }
}

## ---------------------------------------------------------------------------
## Metadata JSON
## ---------------------------------------------------------------------------

repo       <- Sys.getenv("GITHUB_REPOSITORY")
isPrivate  <- Sys.getenv("IS_PRIVATE")
updatedAt  <- Sys.getenv("UPDATED_AT")
sha        <- Sys.getenv("GITHUB_SHA")
run_id     <- Sys.getenv("GITHUB_RUN_ID")
qc_hash    <- Sys.getenv("QC_HASH", unset = "unknown")

repo_safe  <- gsub("/", "_", repo)
if (!nzchar(repo_safe)) repo_safe <- basename(normalizePath(analysis))

timestamp  <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S", tz = "Europe/Copenhagen")

metadata <- list(
  repository    = repo_safe,
  timestamp     = timestamp,
  taf_version   = taf_version,
  qctaf_version = qctaf_version,
  qc_hash       = qc_hash,
  github_sha    = sha,
  github_run_id = run_id,
  isPrivate     = isPrivate,
  updatedAt     = updatedAt,
  failed_checks = failed_checks,
  passed_checks = passed_checks,
  passed        = length(failed_checks) == 0
)

print(metadata)

## Write JSON into the analysis directory (mounted as /repo in Docker)
ts_file <- format(Sys.time(), "%Y-%m-%d_%H-%M", tz = "Europe/Copenhagen")

json_file_name <- file.path(
  analysis,
  paste0(repo_safe, "_", ts_file, ".json")
)

write_json(
  metadata,
  json_file_name,
  pretty      = TRUE,
  auto_unbox  = TRUE
)

## ---------------------------------------------------------------------------
## Exit
## ---------------------------------------------------------------------------

if (length(failed_checks) > 0) {
  cat("\nFAILED CHECKS:\n")
  for (check in failed_checks) {
    cat(" -", check, "\n")
  }
  quit(status = 1)
}

cat("\nAll checks passed.\n")
quit(status = 0)
