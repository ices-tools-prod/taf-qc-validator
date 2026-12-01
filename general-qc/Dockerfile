FROM rocker/r-ver:4.5.2

RUN apt-get update && apt-get install -y --no-install-recommends \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

RUN R -e 'pkgs <- c("icesTAF","TAF", "qcTAF", "jsonlite"); \
    install.packages(pkgs, repos=c( \
    "https://ices-tools-prod.r-universe.dev", \
    "https://cloud.r-project.org", \
    "https://flr.r-universe.dev" \
    )); \
    missing <- pkgs[!pkgs %in% installed.packages()[, "Package"]]; \
    if (length(missing) > 0) stop("Failed to install packages: ", paste(missing, collapse = ", "))'

WORKDIR /validator

COPY validate.R .

ENTRYPOINT ["Rscript", "/validator/validate.R"]