
FROM rocker/r-ver:4.5.2

RUN R -e 'install.packages( \
    c("TAF", "qcTAF", "jsonlite"), \
    repos=c( \
    "https://ices-tools-prod.r-universe.dev", \
    "https://cloud.r-project.org" \
    ))'


WORKDIR /validator

COPY validate.R .

ENTRYPOINT ["Rscript", "/validator/validate.R"]
