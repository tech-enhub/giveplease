# gp_raw load kit: GivePlease receipts and payers

Turns the GivePlease exports (Google Sheets "Donor data - Updated-1/2/3", exported by GivePlease from Amazon RDS for MySQL) into two load-ready files for BigQuery `gp_raw`: `receipts` (one row per receipt, 2018 onwards) and `payers` (one row per payer).

**The output contains personal data** (names in `on_behalf_of`; `gender`, `birth_date`, `birth_date_raw` in payers), loaded as supplied by decision of 8 Dec 2026. Keep these columns out of the data agent and restrict who can read `gp_raw`.

The tables themselves are defined in Terraform (`envs/poc/locals.tf`) from the same schema files used here, so the table and the load can't drift apart.

## Layout

| Path | What it is |
|---|---|
| `schemas/gp_raw/receipts.json`, `payers.json` | BigQuery schemas. Used by Terraform (table definition) and by `bq load`. Every field has an explicit mode and a description. |
| `scripts/receipts_to_csv.py` | The conversion and validation. Standard library only for CSV input; `openpyxl` only for `.xlsx`. |
| `tests/test_receipts_to_csv.py` | 65 trap tests (plus 10 in `tests/test_birth_dates_to_csv.py`): date formats, birth dates, money, flags, duplicates, NULL text, list separators, on-behalf categories, gender, header drift, unknown tabs, reference checks, spreadsheet date cells. |
| `reference/donor_data_updated_20261207.json` | Rows, totals and a content fingerprint per tab for the copy validated on 7 Dec 2026. A conversion of the same data must reproduce them. |
| `evidence/` | Test output and the conversion run on the full data (8 Dec 2026). |

Source files and conversion output never go into git (`data/source/`, `data/out/` are ignored).

## Get the source files

Download **each tab separately as CSV** (File > Download > Comma-separated values) from the three sheets, 10 files in all, into one folder. Keep Google's file names (`<sheet> - <tab>.csv`); the script finds tabs by name.

| Sheet | Tabs |
|---|---|
| Donor data - Updated-1 | All payers selected columns 07-12-2026; All receipts 2018, 2019, 2020, 2021, 2022 |
| Donor data - Updated-2 | All receipts 2023, 2024, 2025 |
| Donor data - Updated-3 | All receipts 2026 |

Use CSV, not `.xlsx`: CSV keeps the dates exactly as displayed (DD/MM/YYYY). A spreadsheet download can turn `06/01/2023` into 1 June; the script refuses such cells.

## Run it

From this `data/` folder:

```bash
python3 -m pytest -q -p no:cacheprovider tests/          # 65 passed
python3 scripts/receipts_to_csv.py --csv-dir source/ --load-id $(date -u +%Y%m%dT%H%M) --out out \
  --reference reference/donor_data_updated_20261207.json --as-of 2026-12-07
```

Exit 0 = **PASS**: load it. Exit 2 = **FAIL**: load nothing; read `out/<load_id>/rejects.csv` and the `problems` in `manifest.json`.

Expected on the 7 Dec 2026 data (about 1 minute):

```
PASS: receipts 1951495, payers 495085, reference matched
```

`--as-of` is the export date: birthdays after it are invalid, and 2-digit birth years up to its year (26) are read as 20YY, higher ones as 19YY.

Output in `out/<load_id>/`: `receipts.csv.gz` (~30 MB), `payers.csv.gz` (~5 MB), `manifest.json`.

## Rules applied

| Source | Becomes | Rule |
|---|---|---|
| OnBehalfOf | `on_behalf_of` | Kept as supplied, trimmed; blank, `-` or `NULL` → NULL. **Personal data** (person's names). |
| OnBehalfOf | `on_behalf_category` | Summary without names: Myself / Family / Business; blank or `-` → Not given; anything else → Named person. Use this, not the names, in reports and the agent. |
| BirthDay (payers) | `birth_date` DATE, `birth_date_raw`, `birth_date_status` | Day first (`20/10/67` = 20 Oct 1967; `D/M/YY`, `D/M/YYYY` or `YYYY-MM-DD`). 2-digit years up to the export year → 20YY, others 19YY. `1/1/00` and `1753-01-01` → `placeholder`; blank/`NULL` → `missing`; impossible, before 1900 or after the export date → `invalid`. `birth_date` is filled only when `valid`; the original text is always in `birth_date_raw`. **Personal data.** |
| Gender (payers) | `gender` | `M` / `F`, upper-cased; blank or `NULL` → NULL. **Personal data.** |
| CountryCode (payers) | `country_code` | Upper-cased; blank or `NULL` → NULL; non-ISO codes (M02…) kept. |
| ReceiptDate | `receipt_date` DATE | DD/MM/YY (2018–2019 tabs, `18` = 2018) or DD/MM/YYYY. Must fall in the tab's year. Never auto-detected. |
| Amount | `amount` NUMERIC | Digits with up to 2 decimals; no commas, currency signs or negatives. Stored to 2 decimals. |
| IsIRASDeduction, IsDeceased, IsDel | BOOL | Only `0` or `1` accepted. |
| ReceiptNo, PayerCode, Code | STRING | Text, so leading zeros survive. ReceiptNo must be unique across all tabs; Code unique in payers. |
| Text `NULL`, blank | NULL | In every column. |
| Spaces | trimmed | Leading, trailing and doubled spaces removed. |
| Comma lists (types, payment modes) | `A, B` | `CSH,NET` → `CSH, NET`; `FITRAH VARIABLE , X` → `FITRAH VARIABLE, X`. Codes are **not** remapped; that is a business rule for the curated layer. |
| All statuses | kept | Voided, Refunded and others stay in `gp_raw` for audit. Totals filter to `Completed` later. |
| – | `_source_file`, `_source_tab`, `_source_row`, `_load_id` | Trace every row to its sheet row and load batch. |

**FAIL** (nothing is loaded): changed or extra columns, an unknown tab, a missing payers tab, a bad date, amount or flag, a blank or repeated receipt number or payer code, a spreadsheet date cell, or rows/totals that differ from `--reference`.

**WARN** (loaded, reported): receipts with a name in `on_behalf_of`, birth date status counts, payer codes missing from payers, blank source or donation types, new status/source/frequency values, unexpected gender values, receipts of SGD 200,000 or more.

On the 7 Dec 2026 data: 93,659 receipts carry a name; birth dates are valid for 124,464 payers, placeholder 139,394, missing 231,201, invalid 26.

## Load (Cloud Shell)

Run from the folder holding `out/<load_id>/` and this kit's `schemas/`. Tables are created by Terraform first.

```bash
LID=<load_id>; B=gs://giveplease-ai-reports-landing; P=giveplease-ai-reports
gsutil cp out/$LID/receipts.csv.gz $B/raw/receipts/$LID/receipts.csv.gz
gsutil cp out/$LID/payers.csv.gz   $B/raw/payers/$LID/payers.csv.gz
gsutil cp out/$LID/manifest.json   $B/raw/_manifests/$LID/manifest.json

bq --location=asia-southeast1 load --source_format=CSV --skip_leading_rows=1 --max_bad_records=0 --replace \
  --time_partitioning_type=MONTH --time_partitioning_field=receipt_date \
  --clustering_fields=mosque_name,status,donation_type \
  $P:gp_raw.receipts $B/raw/receipts/$LID/receipts.csv.gz schemas/gp_raw/receipts.json

bq --location=asia-southeast1 load --source_format=CSV --skip_leading_rows=1 --max_bad_records=0 --replace \
  --clustering_fields=payer_code \
  $P:gp_raw.payers $B/raw/payers/$LID/payers.csv.gz schemas/gp_raw/payers.json
```

`--replace` swaps all rows; the partitioning and clustering flags repeat the Terraform definition so nothing drifts. The manifest records each source tab's fingerprint; the converted files in the bucket follow its 30-day delete rule.

After the load, delete the downloaded CSVs from the laptop and `source/` on VM1: BigQuery is now the copy of record.

## Refreshing with a new export

1. Download the tabs again, run the tests, run the script **without** `--reference`.
2. Compare the new `manifest.json` with the previous one (rows and totals per year: past years should not change).
3. Load as above with a new load id, then write a new reference file once GivePlease confirms the export.

## Corrected birth dates (14 Dec 2026)

GivePlease sent a corrected birth-date file (`PayerCode,CountryCode,Gender,BirthDay`, BirthDay as YYYY-MM-DD, 265,724 payers). It is loaded into its own table, `gp_raw.payer_birth_dates`, so the original `payers` export stays as delivered. `gp_curated.v_payers` uses this date wherever the file has the payer, and the original valid date otherwise.

Only the payer code and the birth date are loaded; Gender and CountryCode in this file are sparser than in `payers` and are dropped.

```bash
python3 scripts/birth_dates_to_csv.py --csv source/payer_birth_dates_20261214.csv \
  --load-id $(date -u +%Y%m%dT%H%M) --out out --as-of 2026-12-14 --expect-rows 265724
```

Expected: `PASS: payer_birth_dates 265724 implausible=1837 placeholder=2898 valid=260989`, with warnings that 509 payers share 1967-10-20 and 393 share 1990-01-01 (possible defaults, to confirm with GivePlease).

Statuses: valid (age 10 to 110 on the export date), placeholder (1753-01-01, 1900-01-01), implausible (age under 10 or over 110), invalid. `birth_date` is filled only when valid.
