#!/bin/sh
set -e
Rscript /repo/quality-check.R
Rscript /repo/script.R
