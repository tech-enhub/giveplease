#!/usr/bin/env python3
"""Convert GivePlease's corrected birth-date export into a load-ready CSV for gp_raw.payer_birth_dates.

Input: one CSV with the header PayerCode,CountryCode,Gender,BirthDay (BirthDay as YYYY-MM-DD),
as shared by GivePlease on 14 Dec 2026 to correct the 2-digit and placeholder birth dates in payers.

Only payer_code and the birth date are loaded (data minimisation): Gender and CountryCode in this
file are sparser than in gp_raw.payers and are not needed, so they are dropped.

Output (in --out/<load_id>/):
  payer_birth_dates.csv.gz   one row per payer (contains personal data: birth dates)
  manifest.json              counts per status, date range, warnings

Status of each birth date, judged on the --as-of date:
  valid        a real date giving an age of 10 to 110
  placeholder  a system default (1753-01-01, 1900-01-01)
  implausible  a real date giving an age under 10 or over 110
  invalid      not a YYYY-MM-DD date, or after the as-of date
birth_date is filled only when the status is valid.

Exit 0 = PASS (load it). Exit 2 = FAIL (load nothing): wrong header, blank or duplicate payer code.
"""
import argparse, csv, gzip, json, os, re, sys
from collections import Counter
from datetime import date, datetime, timezone

HEADER = ["PayerCode", "CountryCode", "Gender", "BirthDay"]
OUT_COLS = ["payer_code", "birth_date", "birth_date_raw", "birth_date_status", "_source_file", "_source_row", "_load_id"]
PLACEHOLDERS = {date(1753, 1, 1), date(1900, 1, 1)}
MIN_AGE, MAX_AGE = 10, 110


def age_on(born, as_of):
    return as_of.year - born.year - ((as_of.month, as_of.day) < (born.month, born.day))


def classify(raw, as_of):
    s = (raw or "").strip()
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", s):
        return None, "invalid"
    try:
        d = date.fromisoformat(s)
    except ValueError:
        return None, "invalid"
    if d in PLACEHOLDERS:
        return None, "placeholder"
    if d > as_of:
        return None, "invalid"
    a = age_on(d, as_of)
    if a < MIN_AGE or a > MAX_AGE:
        return None, "implausible"
    return d, "valid"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--csv", required=True, help="the birth-date CSV from GivePlease")
    ap.add_argument("--load-id", default=datetime.now(timezone.utc).strftime("%Y%m%dT%H%M"))
    ap.add_argument("--out", default="out")
    ap.add_argument("--as-of", default=date.today().isoformat(), help="export date, YYYY-MM-DD")
    ap.add_argument("--expect-rows", type=int, help="fail unless the file has exactly this many data rows")
    args = ap.parse_args()
    as_of = date.fromisoformat(args.as_of)

    problems, warnings = [], []
    out_dir = os.path.join(args.out, args.load_id)
    os.makedirs(out_dir, exist_ok=True)
    seen, status, dates, spikes = set(), Counter(), [], Counter()
    rows_out = []
    src_name = os.path.basename(args.csv)

    with open(args.csv, newline="", encoding="utf-8-sig") as fh:
        r = csv.reader(fh)
        header = [h.strip() for h in next(r, [])]
        if header != HEADER:
            problems.append(f"header is {header}, expected {HEADER}")
        else:
            for n, row in enumerate(r, start=2):
                if not any(v.strip() for v in row):
                    continue
                if len(row) != 4:
                    problems.append(f"row {n}: {len(row)} columns")
                    continue
                code = row[0].strip()
                if not code:
                    problems.append(f"row {n}: blank PayerCode")
                    continue
                if code in seen:
                    problems.append(f"row {n}: duplicate PayerCode {code}")
                    continue
                seen.add(code)
                d, st = classify(row[3], as_of)
                status[st] += 1
                raw = row[3].strip()
                spikes[raw] += 1
                if d:
                    dates.append(d)
                rows_out.append([code, d.isoformat() if d else "", raw, st, src_name, str(n), args.load_id])

    if args.expect_rows is not None and len(rows_out) != args.expect_rows:
        problems.append(f"{len(rows_out)} rows, expected {args.expect_rows}")
    for raw, k in spikes.most_common(5):
        if k >= 300 and raw not in {p.isoformat() for p in PLACEHOLDERS}:
            warnings.append(f"{k} payers share the birth date {raw}: check whether it is a default")

    manifest = {
        "load_id": args.load_id, "source_file": src_name, "as_of": as_of.isoformat(),
        "rows": len(rows_out), "status": dict(status),
        "valid_range": [min(dates).isoformat(), max(dates).isoformat()] if dates else None,
        "warnings": warnings, "problems": problems[:200], "result": "FAIL" if problems else "PASS",
    }
    with open(os.path.join(out_dir, "manifest.json"), "w") as fh:
        json.dump(manifest, fh, indent=2)
    if problems:
        print(f"FAIL: {len(problems)} problem(s); see {out_dir}/manifest.json")
        return 2
    with gzip.open(os.path.join(out_dir, "payer_birth_dates.csv.gz"), "wt", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(OUT_COLS)
        w.writerows(rows_out)
    print(f"PASS: payer_birth_dates {len(rows_out)} " + " ".join(f"{k}={v}" for k, v in sorted(status.items())))
    for w_ in warnings:
        print(f"WARN: {w_}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
