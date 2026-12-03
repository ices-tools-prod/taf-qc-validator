## Run a TAF analysis: install missing dependencies, taf.boot(), source.all()
##
## Usage: Rscript run.R [analysis]
##
## Copies the results (boot/data, data, model, output, report) and a metadata
## JSON file into taf-results/, writes a summary to the GitHub step summary,
## and exits with status 1 if the run fails.

library(TAF)
library(jsonlite)

repos <- c(
  "https://ices-tools-prod.r-universe.dev",
  "https://flr.r-universe.dev",
  "https://fishfollower.r-universe.dev",
  "https://cloud.r-project.org"
)

TZ <- "Europe/Copenhagen"
now <- Sys.time()

args <- commandArgs(trailingOnly = TRUE)
analysis <- normalizePath(if (length(args) > 0) args[1] else ".", mustWork = TRUE)
results_dir <- file.path(analysis, "taf-results")

cat("=== TAF Docker Runner ===\n")
cat("Repository:", analysis, "\n\n")

## Dependencies not in the image are installed in a temporary library.
## Packages from GitHub declared in SOFTWARE.bib are installed later, by
## taf.boot(), so packages still missing here are reported, not fatal.
lib <- file.path(tempdir(), "taf-runner-library")
dir.create(lib, recursive = TRUE, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

missing_deps <- function() {
  dirs <- c(analysis, file.path(analysis, "boot"))
  unique(unlist(lapply(dirs[dir.exists(dirs)], deps, installed = FALSE)))
}
missing <- missing_deps()
if (length(missing) > 0) {
  cat("Installing missing R packages:", paste(missing, collapse = ", "), "\n")
  install.deps(analysis, lib = lib, repos = repos)
}
failed <- missing_deps()
if (length(failed) > 0) {
  cat("Still missing after install.deps():", paste(failed, collapse = ", "), "\n")
}

## Run
setwd(analysis)
step <- function(name, expr) {
  tryCatch(expr, error = function(e) {
    cat(name, "failed:", conditionMessage(e), "\n")
    FALSE
  })
}
boot_passed <- step("taf.boot()", { taf.boot(clean = TRUE); TRUE })
script_status <- if (boot_passed) step("source.all()", as.list(source.all())) else list()
runs_passed <- length(script_status) > 0 && all(vapply(script_status, isTRUE, logical(1)))
passed <- boot_passed && runs_passed

## Collect results
unlink(results_dir, recursive = TRUE)
dir.create(results_dir)
collected <- c("boot/data", "data", "model", "output", "report")
collected <- collected[dir.exists(collected)]
for (d in collected) {
  dir.create(file.path(results_dir, dirname(d)), recursive = TRUE, showWarnings = FALSE)
  file.copy(d, file.path(results_dir, dirname(d)), recursive = TRUE)
}

## Metadata JSON
repo <- Sys.getenv("GITHUB_REPOSITORY")
repo_safe <- if (nzchar(repo)) gsub("/", "_", repo) else basename(analysis)
run_id <- Sys.getenv("GITHUB_RUN_ID")

metadata <- list(
  repository = repo_safe,
  timestamp = format(now, "%Y-%m-%dT%H:%M:%S", tz = TZ),
  taf_version = as.character(packageVersion("TAF")),
  qctaf_version = as.character(packageVersion("qcTAF")),
  github_sha = Sys.getenv("GITHUB_SHA"),
  github_run_id = run_id,
  dependencies = list(missing = missing, failed = failed),
  boot_passed = boot_passed,
  runs_passed = runs_passed,
  script_status = script_status,
  collected_directories = collected,
  results_directory = "taf-results",
  passed = passed
)
json_file <- file.path(
  results_dir,
  paste0(repo_safe, "_", format(now, "%Y-%m-%d_%H-%M-%S", tz = TZ),
         if (nzchar(run_id)) paste0("_", run_id), ".json")
)
write_json(metadata, json_file, pretty = TRUE, auto_unbox = TRUE)

## GitHub step summary
summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")
if (nzchar(summary_file)) {
  pf <- function(x) if (x) "Pass" else "Fail"
  write(c(
    "# TAF Docker Runner Results",
    "",
    sprintf("- **Packages installed:** %s", if (length(missing) == 0) "none" else
      paste(missing, collapse = ", ")),
    if (length(failed) > 0)
      sprintf("- **Still missing before taf.boot():** %s", paste(failed, collapse = ", ")),
    sprintf("- **taf.boot():** %s", pf(boot_passed)),
    sprintf("- **source.all():** %s", pf(runs_passed)),
    sprintf("- **Results directory:** `%s`", "taf-results"),
    ""
  ), summary_file, append = TRUE)
}

if (!passed) {
  quit(status = 1)
}
cat("\nTAF pipeline completed successfully.\n")
