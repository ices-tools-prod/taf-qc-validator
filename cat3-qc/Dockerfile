FROM rocker/r-ver:4.5.2

RUN apt-get update && apt-get install -y --no-install-recommends \
    libxml2 \
    libssl3 \
    libfontconfig1 \
    libfreetype6 \
    libharfbuzz0b \
    libfribidi0 \
    libpng16-16t64 \
    libtiff6 \
    libjpeg8 \
    libcairo2 \
    libuv1 \
    libwebpmux3 \
    && rm -rf /var/lib/apt/lists/*

RUN R -e 'install.packages( \
    c("TAF", "qcTAF", "jsonlite", "cat3advice", "dplyr", "icesAdvice", "officer", "flextable"), \
    repos=c( \
    "https://ices-tools-prod.r-universe.dev", \
    "https://packagemanager.posit.co/cran/__linux__/noble/latest" \
    )); \
    pkgs <- c("TAF", "qcTAF", "jsonlite", "cat3advice", "dplyr", "icesAdvice", "officer", "flextable"); \
    missing <- pkgs[!pkgs %in% installed.packages()[, "Package"]]; \
    if (length(missing) > 0) stop("Failed to install packages: ", paste(missing, collapse = ", "))'

WORKDIR /validator

COPY quality-check.R .

ENTRYPOINT ["Rscript", "/validator/quality-check.R"]
