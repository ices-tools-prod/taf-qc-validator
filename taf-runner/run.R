library(TAF)
library(jsonlite)

package_repositories <- c(
  "https://ices-tools-prod.r-universe.dev",
  "https://flr.r-universe.dev",
  "https://cloud.r-project.org"
)

TZ <- "Europe/Copenhagen"
now <- Sys.time()

args <- commandArgs(trailingOnly = TRUE)
analysis <- normalizePath(if (length(args) > 0) args[1] else ".", mustWork = TRUE)
results_dir <- file.path(analysis, "taf-results")
dependency_library <- file.path(tempdir(), "taf-runner-library")
dir.create(dependency_library, recursive = TRUE, showWarnings = FALSE)
if (!dir.exists(dependency_library)) {
  stop("Failed to create a writable library for target R dependencies.")
}
.libPaths(c(dependency_library, .libPaths()))

cat("=== TAF Docker Runner ===\n")
cat("Repository:", analysis, "\n\n")

read_r_files <- function(path) {
  if (!dir.exists(path)) {
    return(character(0))
  }
  files <- list.files(path, pattern = "\\.[Rr]$", recursive = TRUE, full.names = TRUE)
  unlist(lapply(files, function(file) {
    tryCatch(readLines(file, warn = FALSE), error = function(e) character(0))
  }), use.names = FALSE)
}

extract_declared_packages <- function(lines) {
  text <- paste(lines, collapse = "\n")
  direct <- gregexpr(
    "(?:library|require)[[:space:]]*\\([[:space:]\\n]*(?:package[[:space:]]*=[[:space:]]*)?[\"']?[A-Za-z][A-Za-z0-9.]*",
    text,
    perl = TRUE
  )
  names_from_direct <- character(0)
  if (length(direct) > 0 && direct[[1]][1] != -1) {
    values <- regmatches(text, direct)[[1]]
    names_from_direct <- sub(
      "^.*[[:space:](](?:package[[:space:]]*=[[:space:]]*)?[\"']?",
      "",
      values,
      perl = TRUE
    )
  }

  namespace_match <- gregexpr(
    "[A-Za-z][A-Za-z0-9.]*[[:space:]]*::",
    text,
    perl = TRUE
  )
  names_from_namespace <- character(0)
  if (namespace_match[[1]][1] != -1) {
    values <- regmatches(text, namespace_match)[[1]]
    names_from_namespace <- sub("[[:space:]]*::$", "", values)
  }

  unique(c(names_from_direct, names_from_namespace))
}

read_bib_packages <- function(analysis) {
  bib_file <- file.path(analysis, "SOFTWARE.bib")
  if (!file.exists(bib_file)) {
    boot_bib <- file.path(analysis, "boot", "SOFTWARE.bib")
    bib_file <- if (file.exists(boot_bib)) boot_bib else ""
  }
  if (!nzchar(bib_file)) {
    return(list(packages = character(0), keys = character(0)))
  }

  lines <- readLines(bib_file, warn = FALSE)
  text <- paste(lines, collapse = "\n")

  package_fields <- character(0)
  package_matches <- gregexpr(
    "(?im)^[[:space:]]*(?:package|name)[[:space:]]*=[[:space:]]*[\"'{]([^,\"'}]+)",
    text,
    perl = TRUE
  )
  if (package_matches[[1]][1] != -1) {
    values <- regmatches(text, package_matches)[[1]]
    package_fields <- sub(
      "(?im)^.*=[[:space:]]*[\"'{]",
      "",
      trimws(values),
      perl = TRUE
    )
  }

  entry_matches <- gregexpr(
    "(?im)^[[:space:]]*@[[:alpha:]][[:alnum:]]*[[:space:]]*\\{[[:space:]]*[A-Za-z][A-Za-z0-9.]*[[:space:]]*,",
    text,
    perl = TRUE
  )
  entry_keys <- character(0)
  if (entry_matches[[1]][1] != -1) {
    values <- regmatches(text, entry_matches)[[1]]
    entry_keys <- sub(
      "(?im)^.*\\{[[:space:]]*",
      "",
      values,
      perl = TRUE
    )
    entry_keys <- sub("[[:space:]]*,[[:space:]]*$", "", entry_keys)
  }

  list(
    packages = unique(package_fields),
    keys = unique(entry_keys)
  )
}

install_missing_packages <- function(packages, bibliography_keys = character(0)) {
  packages <- unique(packages[nzchar(packages)])
  installed <- rownames(installed.packages())
  missing <- setdiff(packages, installed)
  keys_to_check <- setdiff(bibliography_keys, installed)
  available_names <- character(0)

  if (length(missing) > 0 || length(keys_to_check) > 0) {
    available <- suppressWarnings(utils::available.packages(repos = package_repositories))
    available_names <- if (is.null(available)) character(0) else rownames(available)
  }

  packages_from_bibliography <- union(
    intersect(bibliography_keys, installed),
    intersect(bibliography_keys, available_names)
  )
  packages <- sort(unique(c(packages, packages_from_bibliography)))
  missing <- setdiff(packages, installed)

  if (length(missing) == 0) {
    cat("R dependencies already installed.\n")
    return(list(requested = packages, missing = character(0), installed = character(0), failed = character(0)))
  }

  cat("Installing missing R packages:", paste(missing, collapse = ", "), "\n")
  installable <- intersect(missing, available_names)
  failed <- setdiff(missing, installable)

  if (length(installable) > 0) {
    utils::install.packages(
      installable,
      lib = dependency_library,
      repos = package_repositories,
      dependencies = TRUE
    )
  }

  now_installed <- rownames(installed.packages())
  failed <- unique(c(failed, setdiff(missing, now_installed)))
  successfully_installed <- intersect(missing, now_installed)

  list(
    requested = packages,
    missing = missing,
    installed = successfully_installed,
    failed = failed
  )
}

collect_results <- function(analysis, destination) {
  dirs <- c("boot/data", "data", "model", "output", "report")
  copied <- character(0)

  if (dir.exists(destination)) {
    unlink(destination, recursive = TRUE)
  }
  dir.create(destination, recursive = TRUE)

  for (relative in dirs) {
    source <- file.path(analysis, relative)
    if (!dir.exists(source)) {
      next
    }
    target <- file.path(destination, relative)
    dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
    file.copy(source, dirname(target), recursive = TRUE)
    copied <- c(copied, relative)
  }

  metadata_files <- list.files(
    analysis,
    pattern = "^[^/]+_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}(_[0-9]+)?\\.json$",
    full.names = TRUE
  )
  if (length(metadata_files) > 0) {
    file.copy(metadata_files, destination)
  }

  copied
}

script_lines <- read_r_files(analysis)
software_packages <- read_bib_packages(analysis)
packages <- unique(c(
  extract_declared_packages(script_lines),
  software_packages$packages
))

dependency_result <- install_missing_packages(packages, software_packages$keys)
if (length(dependency_result$failed) > 0) {
  cat("FAILED: Missing R dependencies:", paste(dependency_result$failed, collapse = ", "), "\n")
  quit(status = 1)
}

data_bib <- file.path(analysis, "boot", "DATA.bib")
if (!file.exists(data_bib)) {
  data_bib <- file.path(analysis, "DATA.bib")
}

if (!file.exists(data_bib)) {
  cat("FAILED: DATA.bib was not found.\n")
  quit(status = 1)
}

owd <- setwd(analysis)
on.exit(setwd(owd), add = TRUE)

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

script_status <- list()
runs_passed <- FALSE

if (boot_passed) {
  pipeline_result <- tryCatch(
    source.all(),
    error = function(e) {
      cat("source.all() failed:", conditionMessage(e), "\n")
      NULL
    }
  )

  if (!is.null(pipeline_result)) {
    script_status <- lapply(as.list(pipeline_result), isTRUE)
    runs_passed <- length(script_status) > 0 && all(unlist(script_status))
  }
}

passed <- boot_passed && runs_passed
repo <- Sys.getenv("GITHUB_REPOSITORY")
repo_safe <- gsub("/", "_", repo)
if (!nzchar(repo_safe)) repo_safe <- basename(normalizePath(analysis))

collected <- collect_results(analysis, results_dir)

metadata <- list(
  repository = repo_safe,
  timestamp = format(now, "%Y-%m-%dT%H:%M:%S", tz = TZ),
  taf_version = as.character(packageVersion("TAF")),
  qctaf_version = as.character(packageVersion("qcTAF")),
  github_sha = Sys.getenv("GITHUB_SHA"),
  github_run_id = Sys.getenv("GITHUB_RUN_ID"),
  dependencies = dependency_result,
  boot_passed = boot_passed,
  runs_passed = runs_passed,
  script_status = script_status,
  collected_directories = collected,
  results_directory = "taf-results",
  passed = passed
)

ts_file <- format(now, "%Y-%m-%d_%H-%M-%S", tz = TZ)
json_file <- file.path(
  analysis,
  paste0(repo_safe, "_", ts_file, if (nzchar(Sys.getenv("GITHUB_RUN_ID"))) paste0("_", Sys.getenv("GITHUB_RUN_ID")), ".json")
)
write_json(metadata, json_file, pretty = TRUE, auto_unbox = TRUE)
if (!file.copy(json_file, results_dir)) {
  stop("Failed to copy run metadata into taf-results.")
}

summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")
if (nzchar(summary_file)) {
  writeLines(c(
    "# TAF Docker Runner Results",
    "",
    sprintf("- **taf.boot():** %s", if (boot_passed) "Pass" else "Fail"),
    sprintf("- **source.all():** %s", if (runs_passed) "Pass" else "Fail"),
    sprintf("- **R dependency failures:** %d", length(dependency_result$failed)),
    sprintf("- **Results directory:** `%s`", "taf-results")
  ), summary_file)
}

if (!passed) {
  quit(status = 1)
}

cat("\nTAF pipeline completed successfully.\n")
cat("Generated results copied to:", results_dir, "\n")
