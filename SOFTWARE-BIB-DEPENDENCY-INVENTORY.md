# ICES TAF `SOFTWARE.bib` Dependency Inventory

This inventory records package citations found through GitHub code search in
`ices-taf` and highlights Linux system dependencies that may be missing from
the `taf-runner` image.

## Search coverage

The paginated `filename:SOFTWARE.bib org:ices-taf` search returned 329 matches.
After excluding backup and underscore-prefixed bibliography files, 318 files
from 317 repository names were inspected. A separate uppercase filename
cross-check was blocked by the GitHub API rate limit, so case-variant-only
files may be missing.

## Linux system dependency candidates

These are additions to consider, not a blanket recommendation to install all
of them. Actual requirements depend on which R packages a target assessment
installs and whether packages are available as binaries.

| Cited R package(s) | Candidate apt package(s) beyond the runner baseline | Example repository evidence | Notes |
| --- | --- | --- | --- |
| `sf` | `libgdal-dev`, `libgeos-dev`, `libproj-dev`, `libudunits2-dev`, `libsqlite3-dev` | [2026_sol.27.4_survey](https://github.com/ices-taf/2026_sol.27.4_survey) | Spatial-library development headers are commonly needed to build `sf` and related dependencies. |
| `rgdal` | `libgdal-dev`, `libproj-dev`, `libgeos-dev` | [2024_ple.27.7d_survey](https://github.com/ices-taf/2024_ple.27.7d_survey), [2025_ple.27.7d_survey](https://github.com/ices-taf/2025_ple.27.7d_survey), [2026_ple.27.7d_survey](https://github.com/ices-taf/2026_ple.27.7d_survey) | `rgdal` is retired. These system libraries do not guarantee that the old R package will install with R 4.5.2; prefer migrating workflows to `sf`. |
| `xlsx`, `XLConnect` | `default-jdk-headless` | [2021_cod.27.47d20_assessment](https://github.com/ices-taf/2021_cod.27.47d20_assessment), [2024_cod.27.46a7d20_data](https://github.com/ices-taf/2024_cod.27.46a7d20_data) | These packages use Java through `rJava`. If R does not detect the JDK, configure it with `R CMD javareconf`. |
| `RODBC` | `unixodbc-dev` | [2021_2007-36_SpecialRequest](https://github.com/ices-taf/2021_2007-36_SpecialRequest) | Needed to compile the R ODBC interface. A database-specific ODBC driver may also be needed at runtime. |
| `TMB`, `lme4`, `glmmTMB` | No additional apt package identified from these citations | [2024_cod.27.46a7d20_data](https://github.com/ices-taf/2024_cod.27.46a7d20_data), [2024_sol.27.7a_assessment](https://github.com/ices-taf/2024_sol.27.7a_assessment) | The runner already includes a C/C++ toolchain, Fortran, BLAS, and LAPACK, which cover the usual compilation requirements for these packages. |

The runner already includes `libxml2-dev`, `libssl-dev`, `libcurl4-openssl-dev`,
and common graphics libraries. This inventory did not identify a cited package
that clearly requires additional system libraries beyond the candidates above.

## Frequently cited software

Counts are bibliography-entry occurrences in the inspected files, not counts
of unique repositories or proof that a package is executed by a workflow.

| Citation key | Occurrences | Citation key | Occurrences |
| --- | ---: | --- | ---: |
| `FLCore` | 80 | `stockassessment` | 66 |
| `FLAssess` | 27 | `FLSAM` | 27 |
| `FLXSA` | 23 | `surveyIndex` | 23 |
| `DATRAS` | 22 | `icesFO` | 21 |
| `icesTAF` | 19 | `FLash` | 18 |
| `FLfse` | 15 | `icesAdvice` | 15 |
| `icesVMS` | 15 | `NephAssess` | 13 |
| `TMB` | 13 | `FLEDA` | 12 |
| `cat3advice` | 12 | `msy` | 12 |
| `ggplot2` | 11 | `viridis` | 10 |

The main package families beyond the runner's fixed package list include FLR
packages (`FLCore`, `FLAssess`, `FLSAM`, `FLXSA`, `FLash`, `FLEDA`), stock
assessment packages (`stockassessment`, `TMB`), and ICES tools (`DATRAS`,
`icesFO`, `icesVMS`, `NephAssess`). Confirm their source repositories are
available wherever runtime package installation occurs; the runner's
`run.R` repository list does not include `flr.r-universe.dev`.

## Runner implementation note

The current `run.R` bibliography reader looks for `package=` or `name=` fields.
The inspected `SOFTWARE.bib` files commonly identify software in BibTeX entry
keys instead, for example `@Manual{FLCore, ...}`. Consequently, citations may
not be discovered by that reader unless the corresponding package is also
referenced by an R script. The script's namespace and `library()` scan remains
a separate source of package names.
