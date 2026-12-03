FROM rocker/r-ver:4.5.2

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    jq \
    jags \
    pkg-config \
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

ENV R_REPOS='c("https://ices-tools-prod.r-universe.dev", "https://flr.r-universe.dev", "https://packagemanager.posit.co/cran/__linux__/noble/latest", "https://redus-imr.github.io/gadget")'

RUN R -e 'repos <- eval(parse(text = Sys.getenv("R_REPOS"))); \
    install.packages(c("remotes", "jsonlite", "dplyr", "ggplot2", "viridis", "officer", "flextable", "TMB", "RTMB", \
                       "plot.matrix", "ellipse"), \
    repos = repos, dependencies = NA, Ncpus = parallel::detectCores())'

# rjags 5.x needs JAGS 5, but Ubuntu 24.04 has JAGS 4.3.2: use rjags 4-18, the last version for JAGS 4
RUN R -e 'repos <- eval(parse(text = Sys.getenv("R_REPOS"))); \
    install.packages("coda", repos = repos); \
    install.packages("https://cran.r-project.org/src/contrib/Archive/rjags/rjags_4-18.tar.gz", repos = NULL, type = "source")'

RUN R -e 'repos <- eval(parse(text = Sys.getenv("R_REPOS"))); \
    install.packages(c("TAF", "icesTAF", "icesSAG", "icesDatsu", "qcTAF", "cat3advice", "icesAdvice", "icesASD", "icesDatsuQC"), \
    repos = repos, dependencies = NA, Ncpus = parallel::detectCores())'

RUN R -e 'repos <- eval(parse(text = Sys.getenv("R_REPOS"))); \
    install.packages(c("ss3om", "a4adiags", "FLa4a", "FLCore", "FLAssess", "FLXSA", "FLfse", "msy"), \
    repos = repos, dependencies = NA, Ncpus = parallel::detectCores())'

RUN R -e 'repos <- eval(parse(text = Sys.getenv("R_REPOS"))); \
    remotes::install_github(c("gadget-framework/gadgetutils", "gadget-framework/gadgetplots", "fishfollower/SAM/stockassessment"), \
    repos = repos, upgrade = "never", Ncpus = parallel::detectCores())'

RUN R -e 'repos <- eval(parse(text = Sys.getenv("R_REPOS"))); \
    install.packages("FLSAM", repos = repos, dependencies = NA, Ncpus = parallel::detectCores()); \
    required <- c("TAF", "icesTAF", "icesSAG", "icesDatsu", "qcTAF", "jsonlite", "cat3advice", "dplyr", "icesAdvice", \
                  "officer", "flextable", "ss3om", "a4adiags", "FLa4a", "FLCore", "FLAssess", "FLXSA", "FLfse", \
                  "icesASD", "icesDatsuQC", "FLSAM", "TMB", "msy", "ggplot2", "viridis", "rjags", "remotes", \
                  "gadgetutils", "gadgetplots", "stockassessment", "RTMB", "plot.matrix", "ellipse"); \
    missing <- required[!required %in% installed.packages()[, "Package"]]; \
    if (length(missing) > 0) stop("Failed to install packages: ", paste(missing, collapse = ", ")); \
    if (packageVersion("TAF") < "4.4.0") stop("run.R needs TAF >= 4.4.0"); \
    if (packageVersion("qcTAF") < "1.0.0") stop("run.R needs qcTAF >= 1.0.0")'

WORKDIR /runner

COPY run.R .

ENTRYPOINT ["Rscript", "/runner/run.R"]
