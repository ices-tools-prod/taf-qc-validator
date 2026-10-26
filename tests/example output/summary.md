# Category 3 TAF Quality Check Results

**TAF Version:** 4.4.0 | **qcTAF Version:** 2026.5.23

## QC Checks

| Check | Status |
|-------|--------|
| dir.exists | ✅ Pass |
| qc.boot.exists | ✅ Pass |
| qc.data.bib.exists | ✅ Pass |
| qc.data.bib.valid | ✅ Pass |
| qc.data.declared | ✅ Pass |
| qc.software.bib.exists | ❌ Fail (optional) |
| qc.software.bib.valid | ❌ Fail (optional) |
| qc.software.declared | ✅ Pass |
| qc.initial.data | ✅ Pass |
| qc.any.scripts.exist | ✅ Pass |
| qc.all.scripts.exist | ✅ Pass |
| qc.only.relative.paths | ✅ Pass |

## Pipeline Execution

- **taf.boot():** ✅
- **data.R:** ✅
- **model.R:** ✅
- **output.R:** ✅
- **report.R:** ✅

**All scripts ran successfully:** ✅

## Generated Artifacts

- `data/catch.csv`
- `data/idx.csv`
- `data/length.csv`
- `model/model_rfb.RData`
- `output/rfb_advice_table.csv`
- `report/advice_rfb.docx`
- `report/f_rfb.png`
- `report/lmean_rfb.png`
- `report/r_b_rfb.png`
- `report/rfb_advice_table.csv`
