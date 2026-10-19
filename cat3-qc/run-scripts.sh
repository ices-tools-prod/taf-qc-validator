#!/bin/sh
set -e
Rscript /pipeline/quality-check.R
Rscript /pipeline/script.R
