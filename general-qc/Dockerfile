FROM rocker/r-ver:4.5.2


RUN R -e 'pkgs <- c("TAF", "qcTAF", "jsonlite"); \
    install.packages(pkgs, repos=c( \
    "https://ices-tools-prod.r-universe.dev", \
    "https://cloud.r-project.org", \
    "https://flr.r-universe.dev" \
    )); \
    missing <- pkgs[!pkgs %in% installed.packages()[, "Package"]]; \
    if (length(missing) > 0) stop("Failed to install packages: ", paste(missing, collapse = ", ")); \
    if (packageVersion("qcTAF") < "1.0.0") stop("validate.R needs qcTAF >= 1.0.0")'

WORKDIR /validator

COPY validate.R .

ENTRYPOINT ["Rscript", "/validator/validate.R"]