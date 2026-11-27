## Category 3 TAF Quality Check & Code Runner
##
## 1. Run qcTAF structural checks (SOFTWARE.bib is optional)
## 2. Run taf.boot() to unpack initial data
## 3. Run TAF::source.all() to execute the analysis pipeline
## 4. Write a GitHub Actions step summary
## 5. Write metadata JSON with QC + execution results

library(TAF)
library(cat3advice)
library(qcTAF)
library(jsonlite)

TZ       <- "Europe/Copenhagen"
now      <- Sys.time()

args     <- commandArgs(trailingOnly = TRUE)
analysis <- normalizePath(if (length(args) > 0) args[1] else ".", mustWork = TRUE)

cat("=== Category 3 TAF Quality Check ===\n")
cat("Validating analysis at:", analysis, "\n\n")

## ---------------------------------------------------------------------------
## 1. QC checks
## ---------------------------------------------------------------------------

qc_tests <- c(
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

qc_custom <- function(analysis = ".") {
  vapply(qc_tests, function(x) {
    fun <- get0(x, mode = "function")
    if (is.null(fun)) stop("QC check function '", x, "' not found", call. = FALSE)
    isTRUE(fun(analysis))
  }, logical(1))
}

results <- qc_custom(analysis)
print(results)

## SOFTWARE.bib is optional for Category 3 templates:
## record its status but do not count it as a failure.
optional_checks <- c("qc.software.bib.exists", "qc.software.bib.valid")

required_results  <- results[!names(results) %in% optional_checks]
failed_checks     <- names(results)[!results]
passed_checks     <- names(results)[results]
qc_passed         <- all(required_results)

cat("\nQC passed (required checks):", qc_passed, "\n")
if (length(failed_checks) > 0) {
  optional_failed <- intersect(failed_checks, optional_checks)
  required_failed <- setdiff(failed_checks, optional_checks)
  if (length(required_failed) > 0) {
    cat("Required checks failed:", paste(required_failed, collapse = ", "), "\n")
  }
  if (length(optional_failed) > 0) {
    cat("Optional checks failed (non-blocking):", paste(optional_failed, collapse = ", "), "\n")
  }
}

## ---------------------------------------------------------------------------
## 2. Run taf.boot() and TAF::source.all()
## ---------------------------------------------------------------------------

boot_passed    <- FALSE
runs           <- FALSE
scripts_status <- list()

if (qc_passed) {

  cat("\n=== Running taf.boot() ===\n")

  owd <- setwd(analysis)

  boot_passed <- tryCatch(
    {
      taf.boot(clean = TRUE)
      TRUE
    },
    error = function(e) {
      cat("taf.boot() failed:", conditionMessage(e), "\n")
      FALSE
    }
  )

  if (boot_passed) {

    cat("\n=== Running TAF::source.all() ===\n")

    script_result <- tryCatch(
      source.all(),
      error = function(e) {
        cat("source.all() failed:", conditionMessage(e), "\n")
        NULL
      }
    )

    if (!is.null(script_result)) {
      ## NA or non-logical statuses count as failures
      scripts_status <- lapply(as.list(script_result), isTRUE)
      runs <- length(scripts_status) > 0 && all(unlist(scripts_status))
    }

  } else {
    cat("Skipping source.all() because taf.boot() failed.\n")
  }

  setwd(owd)

} else {
  cat("\nSkipping pipeline execution because required QC checks failed.\n")
}

passed <- qc_passed && runs

## ---------------------------------------------------------------------------
## 3. Package versions
## ---------------------------------------------------------------------------

taf_version   <- as.character(packageVersion("TAF"))
qctaf_version <- as.character(packageVersion("qcTAF"))

## ---------------------------------------------------------------------------
## 4. GitHub Actions step summary
## ---------------------------------------------------------------------------

summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")

if (nzchar(summary_file)) {

  icon <- function(ok) if (ok) "\u2705" else "\u274C"

  lines <- c(
    "# Category 3 TAF Quality Check Results",
    "",
    sprintf("**TAF Version:** %s | **qcTAF Version:** %s", taf_version, qctaf_version),
    "",
    "## QC Checks",
    "",
    "| Check | Status |",
    "|-------|--------|",
    sprintf(
      "| %s | %s%s |",
      names(results),
      ifelse(results, "\u2705 Pass", "\u274C Fail"),
      ifelse(names(results) %in% optional_checks & !results, " (optional)", "")
    ),
    "",
    "## Pipeline Execution",
    ""
  )

  if (!qc_passed) {
    lines <- c(lines,
      "Pipeline was **not executed** because required QC checks failed.", "")
  } else {
    lines <- c(lines, sprintf("- **taf.boot():** %s", icon(boot_passed)))

    for (nm in names(scripts_status)) {
      lines <- c(lines, sprintf("- **%s:** %s", nm, icon(scripts_status[[nm]])))
    }

    lines <- c(lines, "",
      sprintf("**All scripts ran successfully:** %s", icon(runs)), "")

    ## List generated artifacts
    artifacts <- unlist(lapply(c("data", "model", "output", "report"), function(d) {
      full_d <- file.path(analysis, d)
      if (!dir.exists(full_d)) return(character(0))
      files <- list.files(full_d, recursive = TRUE)
      if (length(files) > 0) file.path(d, files) else character(0)
    }))

    if (length(artifacts) > 0) {
      lines <- c(lines, "## Generated Artifacts", "", sprintf("- `%s`", artifacts))
    }
  }

  writeLines(lines, summary_file)
}

## ---------------------------------------------------------------------------
## 5. Metadata JSON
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
  qc_passed     = qc_passed,
  boot_passed   = boot_passed,
  runs          = runs,
  scripts_status = scripts_status,
  passed        = passed
)

print(metadata)

ts_file <- format(now, "%Y-%m-%d_%H-%M-%S", tz = TZ)

json_file_name <- file.path(
  analysis,
  paste0(repo_safe, "_", ts_file, if (nzchar(run_id)) paste0("_", run_id), ".json")
)

write_json(
  metadata,
  json_file_name,
  pretty     = TRUE,
  auto_unbox = TRUE
)

cat("\nMetadata written to:", json_file_name, "\n")

## ---------------------------------------------------------------------------
## 6. Exit
## ---------------------------------------------------------------------------

if (!passed) {
  if (!qc_passed) {
    cat("\nFAILED: Required QC checks did not pass.\n")
  }
  if (!runs) {
    cat("\nFAILED: Pipeline scripts did not all complete successfully.\n")
  }
  quit(status = 1)
}

cat("\nAll checks passed and all scripts ran successfully.\n")
quit(status = 0)
