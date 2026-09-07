library(qcTAF)

args <- commandArgs(trailingOnly = TRUE)

analysis <- if (length(args) > 0) args[1] else "."

cat("Validating analysis at:", analysis, "\n\n")

results <- qc(analysis)

print(results)

# Write GitHub Actions summary
summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")

validator_version <- Sys.getenv(
       "VALIDATOR_VERSION",
       unset = "unknown"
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
              "**Validator Version:** %s\n\n**qcTAF Version:** %s\n\n",
              validator_version,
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

if (length(failed) > 0) {

  cat("\nFAILED CHECKS:\n")

  for (check in failed) {
    cat(" -", check, "\n")
  }

  quit(status = 1)
}

cat("\nAll checks passed.\n")

quit(status = 0)
