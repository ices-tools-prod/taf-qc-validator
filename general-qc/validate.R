## Run qcTAF quality checks on a TAF analysis
##
## Usage: Rscript validate.R [analysis] [profile]
##   analysis: directory containing the TAF analysis (default ".")
##   profile:  "pre-run" (default) or "post-run", see qcTAF::qc.checks()
##
## Writes a pass/fail table to the GitHub step summary and a metadata JSON
## file into the analysis directory, and exits with status 1 if a required
## check fails.

library(qcTAF)
library(TAF)
library(jsonlite)

TZ <- "Europe/Copenhagen"
now <- Sys.time()

args <- commandArgs(trailingOnly = TRUE)
analysis <- normalizePath(if (length(args) > 0) args[1] else ".", mustWork = TRUE)
profile <- if (length(args) > 1) args[2] else "pre-run"

cat("Validating analysis at:", analysis, "\n")
cat("Profile:", profile, "\n\n")

## Checks
results <- qc.validate(analysis, profile = profile)
print(results)
summary <- qc.summary(results)

taf_version <- as.character(packageVersion("TAF"))
qctaf_version <- as.character(packageVersion("qcTAF"))

## GitHub step summary
summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")
if (nzchar(summary_file)) {
  write(c(
    sprintf("# QC Validation Results (%s)", profile),
    "",
    sprintf("**TAF Version:** %s | **qcTAF Version:** %s", taf_version, qctaf_version),
    "",
    qc.markdown(results),
    ""
  ), summary_file, append = TRUE)
}

## Metadata JSON
repo <- Sys.getenv("GITHUB_REPOSITORY")
repo_safe <- if (nzchar(repo)) gsub("/", "_", repo) else basename(analysis)
run_id <- Sys.getenv("GITHUB_RUN_ID")

metadata <- c(
  list(
    repository = repo_safe,
    timestamp = format(now, "%Y-%m-%dT%H:%M:%S", tz = TZ),
    profile = profile,
    taf_version = taf_version,
    qctaf_version = qctaf_version,
    qc_hash = Sys.getenv("QC_HASH", unset = "unknown"),
    github_sha = Sys.getenv("GITHUB_SHA"),
    github_run_id = run_id,
    isPrivate = Sys.getenv("IS_PRIVATE"),
    updatedAt = Sys.getenv("UPDATED_AT")
  ),
  summary
)

json_file <- file.path(
  analysis,
  paste0(repo_safe, "_", format(now, "%Y-%m-%d_%H-%M-%S", tz = TZ),
         if (nzchar(run_id)) paste0("_", run_id), ".json")
)
write_json(metadata, json_file, pretty = TRUE, auto_unbox = TRUE)

## Exit
report <- function(title, checks) {
  if (length(checks) > 0) cat("\n", title, ":\n", paste0(" - ", checks, "\n"), sep = "")
}
report("OPTIONAL CHECKS (advisory)", summary$warning_checks)
report("SKIPPED CHECKS", summary$skipped_checks)
report("FAILED CHECKS", summary$failed_checks)

if (!summary$passed) {
  quit(status = 1)
}
cat("\nAll required checks passed.\n")
