#!/usr/bin/env python3
"""Convert GivePlease receipt and payer exports into load-ready CSVs for BigQuery gp_raw.

Input: the Google Sheets "Donor data - Updated-1/2/3" downloaded one tab at a time as CSV
(File > Download > Comma-separated values), all in one folder; or .xlsx workbooks.
Tabs are recognised by name: "All receipts YYYY" -> receipts, "All payers ..." -> payers.

Output (in --out/<load_id>/):
  receipts.csv.gz, payers.csv.gz   typed and cleaned (contains personal data)
  manifest.json                    counts, totals, fingerprints, warnings
  rejects.csv                      only when something failed

Exit 0 = PASS (load it). Exit 2 = FAIL (load nothing; read rejects.csv and manifest.json).

Rules (see README): dates parsed by explicit format; BirthDay parsed to a date with its
original text and a status kept; text "NULL" and "-" placeholders become NULL; spaces trimmed;
comma lists normalised to ", "; OnBehalfOf kept and also summarised as a category; nothing is
auto-detected. Personal data (OnBehalfOf names, Gender, BirthDay) is loaded as supplied.
"""
import argparse, csv, glob, gzip, hashlib, io, json, os, re, sys
from collections import Counter, defaultdict
from datetime import date, datetime, timezone
from decimal import Decimal, InvalidOperation

RECEIPT_COLS = ["ReceiptNo", "ReceiptDate", "Amount", "StatusDesc", "IsIRASDeduction", "IsDeceased",
                "SourceTypeName", "DonationType", "DonationTypeName", "SubDonationTypeName", "PaymentMode",
                "PaymentModeName", "PayerCode", "MosqueName", "OnBehalfOf", "FrequencyTypeName"]
PAYER_COLS = ["Code", "CountryCode", "IsDeceased", "IsDel", "PayerTypeCode", "Gender", "BirthDay"]
PERSONAL_COLUMNS = {"receipts": ["on_behalf_of"], "payers": ["gender", "birth_date", "birth_date_raw"]}
BIRTH_PLACEHOLDERS = {"1/1/00", "01/01/00", "1753-01-01"}   # system defaults, not real birthdays

RECEIPT_OUT = ["receipt_no", "receipt_date", "amount", "status", "is_iras_deduction", "is_deceased",
               "source_type", "donation_type", "donation_type_name", "sub_donation_type", "payment_mode",
               "payment_mode_name", "payer_code", "mosque_name", "on_behalf_of", "on_behalf_category", "frequency"]
PAYER_OUT = ["payer_code", "country_code", "is_deceased", "is_deleted", "payer_type", "gender",
             "birth_date", "birth_date_raw", "birth_date_status"]
TRACE_OUT = ["_source_file", "_source_tab", "_source_row", "_load_id"]

KNOWN = {
    "status": {"Completed", "Voided", "Refunded", "Open", "Refund Approved", "Refund Requested",
               "Void Requested", "Void Verified"},
    "frequency": {"One Time", "Initial Monthly", "Recurrent Monthly", "Initial Annually", "Recurrent Annually"},
    "source_type": {"Website", "AXS", "POS", "Terminal", "OCBC", "DBS", "Kiosk", "MCP", "Widget"},
}
LIST_COLS = {"donation_type", "donation_type_name", "sub_donation_type", "payment_mode", "payment_mode_name"}
LARGE_AMOUNT = Decimal("200000")
ON_BEHALF = {"myself": "Myself", "family": "Family", "business": "Business"}

RECEIPT_TAB = re.compile(r"All receipts (\d{4})")
PAYER_TAB = re.compile(r"All payers")


class Rejects:
    def __init__(self):
        self.rows = []
        self.count = Counter()

    def add(self, src, tab, row, column, value, reason):
        self.count[reason] += 1
        if len(self.rows) < 5000:          # keep the file readable; counts stay exact
            self.rows.append([src, tab, row, column, (value or "")[:60], reason])


def clean_text(v):
    """Trim, collapse spaces, text NULL -> None, empty -> None."""
    if v is None:
        return None
    v = re.sub(r"\s+", " ", str(v)).strip()
    if v == "" or v.upper() == "NULL":
        return None
    return v


def clean_list(v):
    """Comma lists: 'CSH,NET' / 'FITRAH VARIABLE , X' -> 'CSH, NET' / 'FITRAH VARIABLE, X'."""
    v = clean_text(v)
    if v is None:
        return None
    parts = [p.strip() for p in v.split(",")]
    parts = [p for p in parts if p]
    return ", ".join(parts) if parts else None


def parse_date(v, tab_year):
    v = (v or "").strip()
    m = re.fullmatch(r"(\d{1,2})/(\d{1,2})/(\d{2}|\d{4})", v)
    if not m:
        raise ValueError("date not DD/MM/YY or DD/MM/YYYY")
    d, mth, y = int(m[1]), int(m[2]), int(m[3])
    if len(m[3]) == 2:
        y += 2000                          # 2-digit years only occur for 2018-2019 receipts
    dt = date(y, mth, d)                   # raises ValueError on impossible dates
    if dt.year != tab_year:
        raise ValueError(f"date year {dt.year} is not the tab year {tab_year}")
    return dt


def parse_amount(v):
    s = (v or "").strip()
    if not re.fullmatch(r"\d+(\.\d{1,2})?", s):
        raise ValueError("amount not a positive number with at most 2 decimals")
    return Decimal(s).quantize(Decimal("0.01"))


def parse_flag(v):
    s = (v or "").strip()
    if s not in ("0", "1"):
        raise ValueError("flag not 0 or 1")
    return "true" if s == "1" else "false"


def on_behalf_category(v):
    s = clean_text(v)
    if s is None or s == "-":
        return "Not given"
    return ON_BEHALF.get(s.lower(), "Named person")


def clean_on_behalf(v):
    s = clean_text(v)
    return None if s is None or s == "-" else s


def parse_birthday(v, as_of):
    """BirthDay -> (date or None, status). Source is D/M/YY (day first, 2-digit year) or YYYY-MM-DD.
    2-digit years up to the as-of year (e.g. 26) are 20YY, higher ones 19YY.
    status: valid | placeholder (1/1/00, 1753-01-01) | missing | invalid (unparseable, impossible,
    before 1900 or after the as-of date)."""
    s = clean_text(v)
    if s is None:
        return None, "missing"
    if s in BIRTH_PLACEHOLDERS:
        return None, "placeholder"
    m = re.fullmatch(r"(\d{1,2})/(\d{1,2})/(\d{2})", s)
    m4 = re.fullmatch(r"(\d{1,2})/(\d{1,2})/(\d{4})", s)
    iso = re.fullmatch(r"(\d{4})-(\d{2})-(\d{2})(?: .*)?", s)
    try:
        if m:
            yy = int(m[3])
            y = 2000 + yy if yy <= as_of.year % 100 else 1900 + yy
            d = date(y, int(m[2]), int(m[1]))
        elif m4:
            d = date(int(m4[3]), int(m4[2]), int(m4[1]))
        elif iso:
            d = date(int(iso[1]), int(iso[2]), int(iso[3]))
        else:
            return None, "invalid"
    except ValueError:
        return None, "invalid"
    if d.year < 1900 or d > as_of:
        return None, "invalid"
    return d, "valid"


def fingerprint_update(h, row):
    h.update(("\x1f".join(row) + "\n").encode("utf-8"))


# ---------------------------------------------------------------- readers

def tabs_from_csv_dir(folder):
    for path in sorted(glob.glob(os.path.join(folder, "*.csv"))):
        name = os.path.basename(path)
        with open(path, newline="", encoding="utf-8-sig") as fh:
            yield name, name, list(csv.reader(fh))


def tabs_from_xlsx(path):
    try:
        import openpyxl
    except ImportError:
        sys.exit("openpyxl is needed for .xlsx input (or download each tab as CSV and use --csv-dir)")
    wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
    for ws in wb.worksheets:
        rows = []
        for r in ws.iter_rows(values_only=True):
            out = []
            for c in r:
                if isinstance(c, datetime):
                    # Spreadsheet turned a DD/MM text into a date; day and month may be swapped.
                    out.append("__DATECELL__" + c.isoformat())
                elif c is None:
                    out.append("")
                elif isinstance(c, float) and c.is_integer():
                    out.append(str(int(c)))
                else:
                    out.append(str(c))
            rows.append(out)
        while rows and not any(x.strip() for x in rows[-1]):
            rows.pop()
        yield os.path.basename(path), ws.title, rows


# ---------------------------------------------------------------- conversion

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--csv-dir", help="folder with one CSV per tab")
    src.add_argument("--xlsx", nargs="+", help="one or more .xlsx workbooks")
    ap.add_argument("--load-id", default=datetime.now(timezone.utc).strftime("%Y%m%dT%H%M"))
    ap.add_argument("--out", default="out")
    ap.add_argument("--reference", help="expected rows / totals / fingerprints per tab (reference/*.json)")
    ap.add_argument("--no-payers", action="store_true", help="allow a run without the payers tab")
    ap.add_argument("--as-of", default=date.today().isoformat(),
                    help="export date (YYYY-MM-DD): birthdays after it are invalid; also sets the 2-digit year pivot")
    a = ap.parse_args()
    as_of = date.fromisoformat(a.as_of)

    tabs = tabs_from_csv_dir(a.csv_dir) if a.csv_dir else (t for p in a.xlsx for t in tabs_from_xlsx(p))
    outdir = os.path.join(a.out, a.load_id)
    os.makedirs(outdir, exist_ok=True)
    rej = Rejects()
    warn = Counter()
    seen_receipts = {}
    receipt_payers = Counter()
    payer_codes = set()
    tab_stats = {}
    unknown_values = defaultdict(Counter)
    large = []

    r_path, p_path = os.path.join(outdir, "receipts.csv.gz"), os.path.join(outdir, "payers.csv.gz")
    r_fh = gzip.open(r_path, "wt", newline="", encoding="utf-8")
    p_fh = gzip.open(p_path, "wt", newline="", encoding="utf-8")
    rw, pw = csv.writer(r_fh), csv.writer(p_fh)
    rw.writerow(RECEIPT_OUT + TRACE_OUT)
    pw.writerow(PAYER_OUT + TRACE_OUT)
    have_payers = False

    for src_file, label, rows in tabs:
        m_r, m_p = RECEIPT_TAB.search(label), PAYER_TAB.search(label)
        if not (m_r or m_p):
            rej.add(src_file, label, 0, "", "", "unrecognised tab name (expected 'All receipts YYYY' or 'All payers ...')")
            continue
        if not rows:
            rej.add(src_file, label, 0, "", "", "empty tab")
            continue
        header = [h.strip() for h in rows[0]]
        expected = RECEIPT_COLS if m_r else PAYER_COLS
        if header != expected:
            rej.add(src_file, label, 1, "header", "|".join(header), "columns differ from the agreed layout")
            continue
        tab = (m_r[0] if m_r else "All payers")
        fp = hashlib.sha256()
        st = {"kind": "receipts" if m_r else "payers", "source_file": src_file, "rows_in": 0, "rows_out": 0}
        if m_r:
            year = int(m_r[1])
            st.update(total=Decimal(0), completed=Decimal(0), date_min=None, date_max=None)
        for i, raw in enumerate(rows[1:], start=2):
            if not any(x.strip() for x in raw):
                continue                                    # blank line (sheet exports end with some)
            raw = (raw + [""] * len(expected))[:len(expected)]
            st["rows_in"] += 1
            fingerprint_update(fp, raw)
            if any(x.startswith("__DATECELL__") for x in raw):
                rej.add(src_file, tab, i, "", "", "a cell was converted to a date by the spreadsheet; download the tab as CSV instead")
                continue
            v = dict(zip(expected, raw))
            trace = [src_file, tab, i, a.load_id]
            try:
                if m_r:
                    rn = clean_text(v["ReceiptNo"])
                    if rn is None:
                        raise ValueError("receipt number blank")
                    if rn in seen_receipts:
                        raise ValueError(f"receipt number already seen in {seen_receipts[rn]}")
                    col = "ReceiptDate"; dt = parse_date(v["ReceiptDate"], year)
                    col = "Amount"; amt = parse_amount(v["Amount"])
                    col = "IsIRASDeduction"; iras = parse_flag(v["IsIRASDeduction"])
                    col = "IsDeceased"; dec = parse_flag(v["IsDeceased"])
                    col = "StatusDesc"; status = clean_text(v["StatusDesc"])
                    if status is None:
                        raise ValueError("status blank")
                    col = "MosqueName"; mosque = clean_text(v["MosqueName"])
                    if mosque is None:
                        raise ValueError("mosque blank")
                    col = "FrequencyTypeName"; freq = clean_text(v["FrequencyTypeName"])
                    if freq is None:
                        raise ValueError("frequency blank")
                    out = {
                        "receipt_no": rn, "receipt_date": dt.isoformat(), "amount": str(amt), "status": status,
                        "is_iras_deduction": iras, "is_deceased": dec,
                        "source_type": clean_text(v["SourceTypeName"]),
                        "donation_type": clean_list(v["DonationType"]),
                        "donation_type_name": clean_list(v["DonationTypeName"]),
                        "sub_donation_type": clean_list(v["SubDonationTypeName"]),
                        "payment_mode": clean_list(v["PaymentMode"]),
                        "payment_mode_name": clean_list(v["PaymentModeName"]),
                        "payer_code": clean_text(v["PayerCode"]),
                        "mosque_name": mosque,
                        "on_behalf_of": clean_on_behalf(v["OnBehalfOf"]),
                        "on_behalf_category": on_behalf_category(v["OnBehalfOf"]),
                        "frequency": freq,
                    }
                    seen_receipts[rn] = f"{tab} row {i}"
                    rw.writerow([out[c] if out[c] is not None else "" for c in RECEIPT_OUT] + trace)
                    st["rows_out"] += 1
                    st["total"] += amt
                    if status == "Completed":
                        st["completed"] += amt
                    st["date_min"] = min(st["date_min"] or dt, dt)
                    st["date_max"] = max(st["date_max"] or dt, dt)
                    if out["payer_code"]:
                        receipt_payers[out["payer_code"]] += 1
                    else:
                        warn["receipts with no payer code (blank or NULL)"] += 1
                    for k in ("status", "frequency", "source_type"):
                        if out[k] is not None and out[k] not in KNOWN[k]:
                            unknown_values[k][out[k]] += 1
                    if out["source_type"] is None:
                        warn["receipts with no source type"] += 1
                    if out["donation_type"] is None:
                        warn["receipts with no donation type"] += 1
                    if amt >= LARGE_AMOUNT:
                        large.append({"receipt_no": rn, "date": dt.isoformat(), "amount": str(amt), "mosque": mosque, "status": status})
                    if out["on_behalf_category"] == "Named person":
                        warn["receipts with a person's name in on_behalf_of (personal data)"] += 1
                else:
                    have_payers = True
                    code = clean_text(v["Code"])
                    if code is None:
                        raise ValueError("payer code blank")
                    if code in payer_codes:
                        raise ValueError("payer code repeated")
                    col = "IsDeceased"; dec = parse_flag(v["IsDeceased"])
                    col = "IsDel"; deleted = parse_flag(v["IsDel"])
                    payer_codes.add(code)
                    gender = clean_text(v["Gender"])
                    if gender is not None:
                        gender = gender.upper()
                        if gender not in ("M", "F"):
                            warn[f"payers with unexpected gender '{gender}'"] += 1
                    bdate, bstatus = parse_birthday(v["BirthDay"], as_of)
                    warn[f"payers birth_date_status = {bstatus}"] += 1
                    country = clean_text(v["CountryCode"])
                    pw.writerow([code, country.upper() if country else "", dec, deleted,
                                 clean_text(v["PayerTypeCode"]) or "", gender or "",
                                 bdate.isoformat() if bdate else "", clean_text(v["BirthDay"]) or "",
                                 bstatus] + trace)
                    st["rows_out"] += 1
            except (ValueError, InvalidOperation) as e:
                rej.add(src_file, tab, i, locals().get("col", ""), v.get(locals().get("col", ""), ""), str(e))
                continue
            finally:
                col = ""
        st["content_sha256"] = fp.hexdigest()
        if m_r:
            st.update(total=str(st["total"]), completed=str(st["completed"]),
                      date_min=str(st["date_min"]), date_max=str(st["date_max"]))
        if tab in tab_stats:
            rej.add(src_file, tab, 0, "", "", f"tab supplied twice (also in {tab_stats[tab]['source_file']})")
        tab_stats[tab] = st

    r_fh.close()
    p_fh.close()

    if not have_payers and not a.no_payers:
        rej.add("", "All payers", 0, "", "", "payers tab missing (use --no-payers to allow)")
    if have_payers:
        missing = [c for c in receipt_payers if c not in payer_codes]
        if missing:
            warn["payer codes on receipts not found in payers (codes)"] = len(missing)
            warn["receipts whose payer code is not in payers"] = sum(receipt_payers[c] for c in missing)
    for k, c in unknown_values.items():
        for val, n in c.items():
            warn[f"new {k} value '{val}'"] = n

    # reconciliation against the validated reference
    ref_problems = []
    if a.reference:
        ref = json.load(open(a.reference))
        for tab, exp in ref["tabs"].items():
            got = tab_stats.get(tab)
            if got is None:
                ref_problems.append(f"{tab}: missing")
                continue
            for k in ("rows_in", "total", "completed"):
                if k in exp and str(got.get(k)) != str(exp[k]):
                    ref_problems.append(f"{tab}: {k} {got.get(k)} != expected {exp[k]}")
            if "content_sha256" in exp and got.get("content_sha256") != exp["content_sha256"]:
                # Same rows and totals but different cell text (e.g. export formatting): flag, don't block.
                warn[f"{tab}: cell content differs from the validated copy (rows and totals still checked)"] = 1
        for tab in tab_stats:
            if tab not in ref["tabs"]:
                ref_problems.append(f"{tab}: not in the reference")
        for p in ref_problems:
            rej.add("", "", 0, "reference", "", p)

    def sha(p):
        h = hashlib.sha256()
        with open(p, "rb") as fh:
            for b in iter(lambda: fh.read(1 << 20), b""):
                h.update(b)
        return h.hexdigest()

    ok = not rej.count
    manifest = {
        "load_id": a.load_id, "result": "PASS" if ok else "FAIL",
        "tables": {
            "receipts": {"file": "receipts.csv.gz", "rows": sum(s["rows_out"] for s in tab_stats.values() if s["kind"] == "receipts"), "sha256": sha(r_path)},
            "payers": {"file": "payers.csv.gz", "rows": sum(s["rows_out"] for s in tab_stats.values() if s["kind"] == "payers"), "sha256": sha(p_path)},
        },
        "tabs": tab_stats,
        "receipts_total": str(sum(Decimal(s["total"]) for s in tab_stats.values() if s["kind"] == "receipts")),
        "receipts_completed": str(sum(Decimal(s["completed"]) for s in tab_stats.values() if s["kind"] == "receipts")),
        "personal_data": {"loaded_columns": PERSONAL_COLUMNS, "note": "loaded as supplied; keep out of the agent and restrict access"},
        "as_of": a.as_of,
        "warnings": dict(warn), "large_receipts": large, "problems": dict(rej.count),
        "reference_checked": bool(a.reference),
    }
    with open(os.path.join(outdir, "manifest.json"), "w") as fh:
        json.dump(manifest, fh, indent=1)
        fh.write("\n")
    if rej.rows:
        with open(os.path.join(outdir, "rejects.csv"), "w", newline="") as fh:
            w = csv.writer(fh)
            w.writerow(["source_file", "tab", "row", "column", "value", "reason"])
            w.writerows(rej.rows)

    for tab, s in sorted(tab_stats.items()):
        extra = f"total {s['total']:>16}  completed {s['completed']:>16}" if s["kind"] == "receipts" else ""
        print(f"{'OK ' if s['rows_in'] == s['rows_out'] else 'BAD'} {tab:22} in {s['rows_in']:>8}  out {s['rows_out']:>8}  {extra}".rstrip())
    for k, n in sorted(warn.items()):
        print(f"WARN {k}: {n}")
    if large:
        print(f"WARN receipts of {LARGE_AMOUNT} or more: {len(large)} (listed in manifest.json)")
    if ok:
        print(f"\nPASS: receipts {manifest['tables']['receipts']['rows']}, payers {manifest['tables']['payers']['rows']}"
              f"{', reference matched' if a.reference else ''} -> {outdir}")
        return 0
    print(f"\nFAIL: {sum(rej.count.values())} problem(s): {dict(rej.count)}. Load nothing. See {outdir}/rejects.csv")
    return 2


if __name__ == "__main__":
    sys.exit(main())
