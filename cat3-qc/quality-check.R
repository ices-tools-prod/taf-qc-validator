# Run QC first then run the scripts:

library(TAF)
library(cat3advice)
library(qcTAF)

args <- commandArgs(trailingOnly = TRUE)
analysis <- if (length(args) > 0) args[1] else "."

cat("Validating analysis at:", analysis, "\n\n")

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

# Write GitHub Actions summary
summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")

taf_version <- as.character(
       packageVersion("TAF")
)

qctaf_version <- as.character(
  packageVersion("qcTAF")
)
if (nzchar(summary_file)) {

  cat(
    "# QC Validation Results\n\n",
    file = summary_file
  )

  cat(
      sprintf(
              "**TAF Version:** %s\n\n**qcTAF Version:** %s\n\n",
              taf_version,
              qctaf_version
      ),
      file = summary_file,
      append = TRUE
      
  )

  for (i in seq_along(results)) {

    status <- if (results[i]) "✅ Pass" else "❌ Fail"

    cat(
      sprintf(
        "- %s : %s\n",
        names(results)[i],
        status
      ),
      file = summary_file,
      append = TRUE
    )
  }
}

failed <- names(results)[!results]


# Write metadata 
library(jsonlite)
repo <- Sys.getenv("GITHUB_REPOSITORY")
isPrivate <- Sys.getenv("IS_PRIVATE") 
updatedAt <- Sys.getenv("UPDATED_AT")
sha <- Sys.getenv("GITHUB_SHA")
repo <- gsub("/", "_", repo)
run_id <- Sys.getenv("GITHUB_RUN_ID")
qc_hash <- Sys.getenv("QC_HASH",
                        unset = "unknown")
failed_checks <- names(results)[!results]
passed_checks <- names(results)[results]

metadata <- list(
  repository = repo,
  timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%S", tz = "Europe/Copenhagen"),
  taf_version = taf_version,
  qctaf_version = qctaf_version,
  qc_hash = qc_hash,
  github_sha = sha,
  isPrivate = isPrivate,
  updatedAt = updatedAt,
  failed_checks = failed_checks,
  passed_checks = passed_checks,
  passed = length(failed_checks) == 0
)


print(metadata)

jsonsep <- ".json"
timestamp <- format(Sys.time(), "%Y-%m-%d_%H-%M", tz = "Europe/Copenhagen")

json_file_name <- paste0(
  "/repo/",
  repo,
  "_",
  timestamp,
  ".json"
)


write_json(
  metadata,
  json_file_name,
  pretty = TRUE,
  auto_unbox = TRUE
)




# Failed Checks - test will fail
if (length(failed) > 0) {

  cat("\nFAILED CHECKS:\n")

  for (check in failed) {
    cat(" -", check, "\n")
  }

  quit(status = 1)
}





# Exit program - no failed checks so green 
cat("\nAll checks passed.\n")
quit(status = 0)
