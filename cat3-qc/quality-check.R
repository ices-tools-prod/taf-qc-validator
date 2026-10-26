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

args     <- commandArgs(trailingOnly = TRUE)
analysis <- if (length(args) > 0) args[1] else "."

cat("=== Category 3 TAF Quality Check ===\n")
cat("Validating analysis at:", analysis, "\n\n")

## ---------------------------------------------------------------------------
## 1. QC checks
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

  owd <- getwd()
  setwd(analysis)

  boot_result <- tryCatch(
    {
      taf.boot(clean = TRUE)
      TRUE
    },
    error = function(e) {
      cat("taf.boot() failed:", conditionMessage(e), "\n")
      FALSE
    }
  )
  boot_passed <- boot_result

  if (boot_passed) {

    cat("\n=== Running TAF::source.all() ===\n")

    script_result <- tryCatch(
      {
        out <- source.all()
        out
      },
      error = function(e) {
        cat("source.all() failed:", conditionMessage(e), "\n")
        NULL
      }
    )

    if (!is.null(script_result)) {
      runs <- all(script_result)
      scripts_status <- as.list(script_result)
    } else {
      runs <- FALSE
    }

  } else {
    cat("Skipping source.all() because taf.boot() failed.\n")
  }

  setwd(owd)

} else {
  cat("\nSkipping pipeline execution because required QC checks failed.\n")
}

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

  cat("# Category 3 TAF Quality Check Results\n\n", file = summary_file)

  cat(
    sprintf(
      "**TAF Version:** %s | **qcTAF Version:** %s\n\n",
      taf_version, qctaf_version
    ),
    file = summary_file, append = TRUE
  )

  ## QC results table
  cat("## QC Checks\n\n", file = summary_file, append = TRUE)
  cat("| Check | Status |\n|-------|--------|\n", file = summary_file, append = TRUE)

  for (i in seq_along(results)) {
    nm     <- names(results)[i]
    status <- if (results[i]) "\u2705 Pass" else "\u274C Fail"
    note   <- if (nm %in% optional_checks && !results[i]) " (optional)" else ""
    cat(
      sprintf("| %s | %s%s |\n", nm, status, note),
      file = summary_file, append = TRUE
    )
  }

  ## Pipeline execution results
  cat("\n## Pipeline Execution\n\n", file = summary_file, append = TRUE)

  if (!qc_passed) {
    cat("Pipeline was **not executed** because required QC checks failed.\n\n",
        file = summary_file, append = TRUE)
  } else {
    boot_icon <- if (boot_passed) "\u2705" else "\u274C"
    cat(sprintf("- **taf.boot():** %s\n", boot_icon),
        file = summary_file, append = TRUE)

    if (length(scripts_status) > 0) {
      for (nm in names(scripts_status)) {
        icon <- if (scripts_status[[nm]]) "\u2705" else "\u274C"
        cat(sprintf("- **%s:** %s\n", nm, icon),
            file = summary_file, append = TRUE)
      }
    }

    runs_icon <- if (runs) "\u2705" else "\u274C"
    cat(sprintf("\n**All scripts ran successfully:** %s\n\n", runs_icon),
        file = summary_file, append = TRUE)

    ## List generated artifacts
    artifact_dirs <- c("data", "model", "output", "report")
    artifacts <- character(0)
    for (d in artifact_dirs) {
      full_d <- file.path(analysis, d)
      if (dir.exists(full_d)) {
        files <- list.files(full_d, recursive = TRUE)
        if (length(files) > 0) {
          artifacts <- c(artifacts, file.path(d, files))
        }
      }
    }

    if (length(artifacts) > 0) {
      cat("## Generated Artifacts\n\n", file = summary_file, append = TRUE)
      for (a in artifacts) {
        cat(sprintf("- `%s`\n", a), file = summary_file, append = TRUE)
      }
    }
  }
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
  qc_passed     = qc_passed,
  boot_passed   = boot_passed,
  runs          = runs,
  scripts_status = scripts_status,
  passed        = qc_passed && runs
)

print(metadata)

ts_file <- format(Sys.time(), "%Y-%m-%d_%H-%M", tz = "Europe/Copenhagen")

json_file_name <- file.path(
  analysis,
  paste0(repo_safe, "_", ts_file, ".json")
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

overall_passed <- qc_passed && runs

if (!overall_passed) {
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
