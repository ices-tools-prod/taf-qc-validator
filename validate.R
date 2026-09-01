#!/usr/bin/env Rscript

library(qcTAF)

args <- commandArgs(trailingOnly = TRUE)

analysis <- if (length(args) > 0) args[1] else "."

cat("Validating analysis at:", analysis, "\n\n")

results <- qc(analysis)

print(results)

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
