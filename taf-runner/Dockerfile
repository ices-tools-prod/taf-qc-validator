FROM rocker/r-ver:4.5.2

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    jq \
    build-essential \
    gfortran \
    default-jdk-headless \
    libgsl-dev \
    liblapack-dev \
    libblas-dev \
    libgdal-dev \
    libgeos-dev \
    libproj-dev \
    libudunits2-dev \
    libsqlite3-dev \
    libabsl-dev \
    cmake \
    unixodbc-dev \
    libxml2-dev \
    libssl-dev \
    libfontconfig1-dev \
    libfreetype6-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libpng-dev \
    libtiff-dev \
    libjpeg-dev \
    libcairo2-dev \
    libuv1-dev \
    libcurl4-openssl-dev \
    && rm -rf /var/lib/apt/lists/* \
    && R CMD javareconf

RUN R -e 'cran_pkgs <- c("TAF", "icesTAF", "icesSAG", "icesDatsu", "qcTAF", "jsonlite", "cat3advice", "dplyr", "icesAdvice", "officer", "flextable", "ss3om", "a4adiags", "FLa4a", \
    "FLCore", "FLAssess", "FLXSA", "FLfse", "icesASD", "icesDatsuQC", "FLSAM", "TMB", "msy", "ggplot2", "viridis", "rjags", "remotes"); \
    repos <- c( \
      "https://ices-tools-prod.r-universe.dev", \
      "https://flr.r-universe.dev", \
      "https://cloud.r-project.org", \
      "https://redus-imr.github.io/gadget" \
    ); \
    install.packages(cran_pkgs, repos = repos, dependencies = NA); \
    remotes::install_github(c("gadget-framework/gadgetutils", "gadget-framework/gadgetplots", "fishfollower/SAM/stockassessment"), repos = repos, upgrade = "never"); \
    all_pkgs <- c(cran_pkgs, "gadgetutils", "gadgetplots"); \
    missing <- all_pkgs[!all_pkgs %in% installed.packages()[, "Package"]]; \
    if (length(missing) > 0) stop("Failed to install packages: ", paste(missing, collapse = ", "))'

WORKDIR /runner

COPY run.R .

ENTRYPOINT ["Rscript", "/runner/run.R"]