library(qcTAF)
library(TAF)
library(jsonlite)

TZ  <- "Europe/Copenhagen"
now <- Sys.time()

args <- commandArgs(trailingOnly = TRUE)
analysis <- normalizePath(if (length(args) > 0) args[1] else ".", mustWork = TRUE)

cat("Validating analysis at:", analysis, "\n\n")
#
#install.deps(repos =
 #   c(
  #    CRAN = "https://cloud.r-project.org",
   #   fishfollower = "https://fishfollower.r-universe.dev",
    #  flr = "https://flr.r-universe.dev",
     # icestoolsprod = "https://ices-tools-prod.r-universe.dev",
      #noaa = "https://noaa-fisheries-integrated-toolbox.r-universe.dev"
   # ))

## ---------------------------------------------------------------------------
## QC checks
## ---------------------------------------------------------------------------
run_taf_step <- function(expr, dir) {
  old_wd <- setwd(dir)
  on.exit(setwd(old_wd), add = TRUE)

  tryCatch(
    {
      res <- force(expr)
      length(res) > 0 && all(vapply(res, isTRUE, logical(1)))
    },
    error = function(e) {
      message("TAF step failed: ", conditionMessage(e))
      FALSE
    }
  )
}

tafBootRuns  <- run_taf_step(taf.boot(), analysis)
tafSourceAll <- run_taf_step(source.all(), analysis)

results <- c(
  qc(analysis),
  tafBootRuns  = tafBootRuns,
  tafSourceAll = tafSourceAll
)
results <- vapply(results, isTRUE, logical(1))

## Optional / advisory checks:
## - SOFTWARE.bib and related checks are optional if software is not declared.
## - qc.data.bib.processed is advisory for static QC without running taf.boot().
## - qc.all.scripts.exist is advisory as long as any scripts exist.
optional_checks <- c(
  "tafBootRuns",
  "tafSourceAll", 
  "qc.data.bib.processed",
  "qc.software.bib.exists",
  "qc.software.bib.valid",
  "qc.software.bib.processed",
  "qc.software.declared"
)

if (isTRUE(results[["qc.any.scripts.exist"]])) {
  optional_checks <- c(optional_checks, "qc.all.scripts.exist")
}

passed_checks  <- names(results)[results]
failed_all     <- names(results)[!results]

warning_checks <- intersect(failed_all, optional_checks)
failed_checks  <- setdiff(failed_all, optional_checks)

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

  status <- ifelse(
    results, "\u2705 Pass",
    ifelse(names(results) %in% optional_checks, "\u26A0\uFE0F Optional", "\u274C Fail")
  )

  writeLines(c(
    "# QC Validation Results",
    "",
    sprintf("**TAF Version:** %s | **qcTAF Version:** %s", taf_version, qctaf_version),
    "",
    "| Check | Status |",
    "|---|---|",
    sprintf("| %s | %s |", names(results), status)
  ), summary_file)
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

timestamp  <- format(now, "%Y-%m-%dT%H:%M:%S", tz = TZ)

metadata <- list(
  repository     = repo_safe,
  timestamp      = timestamp,
  taf_version    = taf_version,
  qctaf_version  = qctaf_version,
  qc_hash        = qc_hash,
  github_sha     = sha,
  github_run_id  = run_id,
  isPrivate      = isPrivate,
  updatedAt      = updatedAt,
  failed_checks  = failed_checks,
  warning_checks = warning_checks,
  tafBootRuns    = tafBootRuns,
  tafSourceAll   = tafSourceAll,
  passed_checks  = passed_checks,
  passed         = length(failed_checks) == 0
)

print(metadata)

## Write JSON into the analysis directory (mounted as /repo in Docker)
ts_file <- format(now, "%Y-%m-%d_%H-%M-%S", tz = TZ)

json_file_name <- file.path(
  analysis,
  paste0(repo_safe, "_", ts_file, if (nzchar(run_id)) paste0("_", run_id), ".json")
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

if (length(warning_checks) > 0) {
  cat("\nOPTIONAL CHECKS (advisory):\n")
  for (check in warning_checks) {
    cat(" -", check, "\n")
  }
}

if (length(failed_checks) > 0) {
  cat("\nFAILED CHECKS:\n")
  for (check in failed_checks) {
    cat(" -", check, "\n")
  }
  quit(status = 1)
}

if (length(warning_checks) > 0) {
  cat("\nAll required checks passed (with", length(warning_checks), "optional check(s) flagged).\n")
} else {
  cat("\nAll checks passed.\n")
}
quit(status = 0)
