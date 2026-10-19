
FROM rocker/r-ver:4.5.2

RUN R -e 'install.packages( \
    c("TAF", "qcTAF", "jsonlite", "cat3advice", "dplyr", "icesAdvice", "officer", "flextable"), \
    repos=c( \
    "https://ices-tools-prod.r-universe.dev", \
    "https://cloud.r-project.org" \
    ))'


WORKDIR /pipeline

COPY quality-check.R .
COPY script.R .
CMD ["sh", "/pipeline/run.sh"]
