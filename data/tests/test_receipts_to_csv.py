"""Trap tests for scripts/receipts_to_csv.py. Run from data/: python3 -m pytest -q tests/"""
import csv, gzip, json, os, subprocess, sys
import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "..", "scripts", "receipts_to_csv.py")
RH = ["ReceiptNo", "ReceiptDate", "Amount", "StatusDesc", "IsIRASDeduction", "IsDeceased", "SourceTypeName",
      "DonationType", "DonationTypeName", "SubDonationTypeName", "PaymentMode", "PaymentModeName", "PayerCode",
      "MosqueName", "OnBehalfOf", "FrequencyTypeName"]
PH = ["Code", "CountryCode", "IsDeceased", "IsDel", "PayerTypeCode", "Gender", "BirthDay"]


def rec(no="R1", d="06/01/2023", amt="1000", status="Completed", payer="P1", obo="", pm="CSH", pmn="CASH",
        dt="HARTA", src="Terminal", sub="ZAKAT SAVINGS", freq="One Time", iras="1", dec="0", mosque="AN NUR"):
    return [no, d, amt, status, iras, dec, src, dt, "Zakat Harta", sub, pm, pmn, payer, mosque, obo, freq]


def payer(code="P1", cc="SG", dec="0", dele="0", typ="Personal", g="M", bd="1/1/80"):
    return [code, cc, dec, dele, typ, g, bd]


def run(tmp_path, tabs, extra=()):
    src = tmp_path / "in"
    src.mkdir(exist_ok=True)
    for name, header, rows in tabs:
        with open(src / f"Donor data - {name}.csv", "w", newline="") as fh:
            w = csv.writer(fh)
            w.writerow(header)
            w.writerows(rows)
    out = tmp_path / "out"
    p = subprocess.run([sys.executable, SCRIPT, "--csv-dir", str(src), "--load-id", "T1", "--out", str(out), *extra],
                       capture_output=True, text=True)
    d = out / "T1"
    man = json.load(open(d / "manifest.json")) if (d / "manifest.json").exists() else {}
    rows = list(csv.DictReader(gzip.open(d / "receipts.csv.gz", "rt"))) if (d / "receipts.csv.gz").exists() else []
    prs = list(csv.DictReader(gzip.open(d / "payers.csv.gz", "rt"))) if (d / "payers.csv.gz").exists() else []
    return p.returncode, man, rows, prs, p.stdout


def base(rows, year="2023", payers=None):
    return [(f"All receipts {year}", RH, rows), ("All payers selected columns", PH, payers or [payer()])]


# ---------------------------------------------------------------- happy path and formats

def test_pass_and_types(tmp_path):
    code, man, rows, prs, _ = run(tmp_path, base([rec()]))
    assert code == 0 and man["result"] == "PASS"
    r = rows[0]
    assert r["receipt_date"] == "2023-01-06"          # DD/MM, not MM/DD
    assert r["amount"] == "1000.00"
    assert r["is_iras_deduction"] == "true" and r["is_deceased"] == "false"
    assert r["_source_tab"] == "All receipts 2023" and r["_source_row"] == "2" and r["_load_id"] == "T1"


def test_two_digit_year_2019(tmp_path):
    code, _, rows, _, _ = run(tmp_path, base([rec(d="24/05/19")], year="2019"))
    assert code == 0 and rows[0]["receipt_date"] == "2019-05-24"


def test_single_digit_day_month(tmp_path):
    code, _, rows, _, _ = run(tmp_path, base([rec(d="5/1/2023")]))
    assert code == 0 and rows[0]["receipt_date"] == "2023-01-05"


@pytest.mark.parametrize("bad", ["2023-01-06", "06-01-2023", "31/02/2023", "13/13/2023", ""])
def test_bad_dates_fail(tmp_path, bad):
    assert run(tmp_path, base([rec(d=bad)]))[0] == 2


def test_date_in_wrong_year_tab_fails(tmp_path):
    assert run(tmp_path, base([rec(d="06/01/2024")]))[0] == 2


@pytest.mark.parametrize("bad", ["1,000", "$5", "-5", "1.234", "abc", "", "5 "])
def test_bad_amounts_fail(tmp_path, bad):
    code = run(tmp_path, base([rec(amt=bad)]))[0]
    assert code == (0 if bad == "5 " else 2)            # a trailing space alone is tolerated


def test_amount_two_decimals_kept_exact(tmp_path):
    code, _, rows, _, _ = run(tmp_path, base([rec(amt="30.6"), rec(no="R2", amt="0.01")]))
    assert code == 0 and [r["amount"] for r in rows] == ["30.60", "0.01"]


@pytest.mark.parametrize("bad", ["2", "yes", ""])
def test_bad_flags_fail(tmp_path, bad):
    assert run(tmp_path, base([rec(iras=bad)]))[0] == 2


# ---------------------------------------------------------------- identity and duplicates

def test_duplicate_receipt_across_tabs_fails(tmp_path):
    tabs = [("All receipts 2023", RH, [rec(no="R1")]), ("All receipts 2024", RH, [rec(no="R1", d="01/01/2024")]),
            ("All payers", PH, [payer()])]
    assert run(tmp_path, tabs)[0] == 2


def test_blank_receipt_fails(tmp_path):
    assert run(tmp_path, base([rec(no="")]))[0] == 2


def test_leading_zero_payer_kept(tmp_path):
    code, _, rows, _, _ = run(tmp_path, base([rec(payer="0123456789")], payers=[payer("0123456789")]))
    assert code == 0 and rows[0]["payer_code"] == "0123456789"


def test_payer_missing_from_payers_warns_only(tmp_path):
    code, man, _, _, _ = run(tmp_path, base([rec(payer="NOPE")]))
    assert code == 0 and man["warnings"]["receipts whose payer code is not in payers"] == 1


# ---------------------------------------------------------------- cleaning

def test_null_text_becomes_null(tmp_path):
    code, man, rows, _, _ = run(tmp_path, base([rec(payer="NULL", dt="NULL", pm="NULL", pmn="NULL")]))
    r = rows[0]
    assert code == 0 and r["payer_code"] == "" and r["donation_type"] == "" and r["payment_mode"] == ""
    assert man["warnings"]["receipts with no payer code (blank or NULL)"] == 1


def test_lists_and_spaces_normalised(tmp_path):
    code, _, rows, _, _ = run(tmp_path, base([rec(pm="CSH,NET", pmn="NETS, NETS QR  ", sub="FITRAH VARIABLE , Surcharge AXS")]))
    r = rows[0]
    assert code == 0
    assert r["payment_mode"] == "CSH, NET" and r["payment_mode_name"] == "NETS, NETS QR"
    assert r["sub_donation_type"] == "FITRAH VARIABLE, Surcharge AXS"


def test_blank_source_type_warns(tmp_path):
    code, man, rows, _, _ = run(tmp_path, base([rec(src="")]))
    assert code == 0 and rows[0]["source_type"] == "" and man["warnings"]["receipts with no source type"] == 1


def test_new_status_value_warns_not_fails(tmp_path):
    code, man, _, _, _ = run(tmp_path, base([rec(status="On Hold")]))
    assert code == 0 and "new status value 'On Hold'" in man["warnings"]


# ---------------------------------------------------------------- personal data (loaded as supplied)

@pytest.mark.parametrize("obo,kept,cat", [("Myself", "Myself", "Myself"), ("myself ", "myself", "Myself"),
                                          ("Family", "Family", "Family"), ("Business", "Business", "Business"),
                                          ("-", "", "Not given"), ("", "", "Not given"), ("NULL", "", "Not given"),
                                          ("Siti  Binte Ahmad ", "Siti Binte Ahmad", "Named person"),
                                          ("Mother", "Mother", "Named person")])
def test_on_behalf_kept_and_categorised(tmp_path, obo, kept, cat):
    code, _, rows, _, _ = run(tmp_path, base([rec(obo=obo)]))
    assert code == 0 and rows[0]["on_behalf_of"] == kept and rows[0]["on_behalf_category"] == cat


@pytest.mark.parametrize("raw,bd,status", [
    ("20/10/67", "1967-10-20", "valid"),          # day first, 19YY
    ("5/3/05", "2005-03-05", "valid"),            # 2-digit year <= export year -> 20YY
    ("1/1/90", "1990-01-01", "valid"),
    ("15/8/1975", "1975-08-15", "valid"),
    ("1/1/00", "", "placeholder"),                # system default
    ("1753-01-01", "", "placeholder"),            # SQL Server minimum date
    ("NULL", "", "missing"), ("", "", "missing"),
    ("31/2/80", "", "invalid"),                   # impossible date
    ("13/13/80", "", "invalid"),
    ("1850-06-01", "", "invalid"),                # before 1900
    ("25/12/26", "", "invalid"),                  # after the export date
    ("abc", "", "invalid"),
])
def test_birthday_parsing(tmp_path, raw, bd, status):
    code, _, _, prs, _ = run(tmp_path, base([rec()], payers=[payer(bd=raw)]), ["--as-of", "2026-12-07"])
    p = prs[0]
    assert code == 0 and p["birth_date"] == bd and p["birth_date_status"] == status
    assert p["birth_date_raw"] == ("" if raw in ("NULL", "") else raw)


@pytest.mark.parametrize("g,out", [("M", "M"), ("f", "F"), ("NULL", ""), ("", "")])
def test_gender_cleaned(tmp_path, g, out):
    code, _, _, prs, _ = run(tmp_path, base([rec()], payers=[payer(g=g)]))
    assert code == 0 and prs[0]["gender"] == out


def test_payer_columns(tmp_path):
    code, man, _, prs, _ = run(tmp_path, base([rec()]))
    assert code == 0 and list(prs[0]) == ["payer_code", "country_code", "is_deceased", "is_deleted", "payer_type",
                                          "gender", "birth_date", "birth_date_raw", "birth_date_status",
                                          "_source_file", "_source_tab", "_source_row", "_load_id"]
    assert man["personal_data"]["loaded_columns"]["payers"] == ["gender", "birth_date", "birth_date_raw"]


def test_payer_country_null_text(tmp_path):
    code, _, _, prs, _ = run(tmp_path, base([rec()], payers=[payer(cc="NULL")]))
    assert code == 0 and prs[0]["country_code"] == ""


def test_duplicate_payer_fails(tmp_path):
    assert run(tmp_path, base([rec()], payers=[payer(), payer()]))[0] == 2


# ---------------------------------------------------------------- structure

def test_header_drift_fails(tmp_path):
    h = RH[:-1] + ["Frequency"]
    tabs = [("All receipts 2023", h, [rec()]), ("All payers", PH, [payer()])]
    assert run(tmp_path, tabs)[0] == 2


def test_extra_column_fails(tmp_path):
    tabs = [("All receipts 2023", RH + ["Address"], [rec() + ["1 Main St"]]), ("All payers", PH, [payer()])]
    assert run(tmp_path, tabs)[0] == 2


def test_unknown_tab_fails(tmp_path):
    tabs = base([rec()]) + [("Sheet1", RH, [rec(no="R9")])]
    assert run(tmp_path, tabs)[0] == 2


def test_missing_payers_fails_unless_allowed(tmp_path):
    tabs = [("All receipts 2023", RH, [rec()])]
    assert run(tmp_path, tabs)[0] == 2
    assert run(tmp_path, tabs, ["--no-payers"])[0] == 0


def test_blank_lines_ignored(tmp_path):
    code, man, rows, _, _ = run(tmp_path, base([rec(), [""] * 16, rec(no="R2")]))
    assert code == 0 and len(rows) == 2 and man["tabs"]["All receipts 2023"]["rows_in"] == 2


def test_reference_mismatch_fails(tmp_path):
    ref = tmp_path / "ref.json"
    ref.write_text(json.dumps({"tabs": {"All receipts 2023": {"rows_in": 2, "total": "1000.00", "completed": "1000.00"},
                                        "All payers": {"rows_in": 1}}}))
    assert run(tmp_path, base([rec()]), ["--reference", str(ref)])[0] == 2


def test_reference_match_passes(tmp_path):
    ref = tmp_path / "ref.json"
    ref.write_text(json.dumps({"tabs": {"All receipts 2023": {"rows_in": 1, "total": "1000.00", "completed": "1000.00"},
                                        "All payers": {"rows_in": 1}}}))
    assert run(tmp_path, base([rec()]), ["--reference", str(ref)])[0] == 0


def test_xlsx_date_cell_fails(tmp_path):
    openpyxl = pytest.importorskip("openpyxl")
    from datetime import datetime
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = "All receipts 2023"
    ws.append(RH)
    r = rec()
    r[1] = datetime(2023, 6, 1)          # sheet turned 06/01/2023 into 1 June
    ws.append(r)
    ws2 = wb.create_sheet("All payers")
    ws2.append(PH)
    ws2.append(payer())
    path = tmp_path / "book.xlsx"
    wb.save(path)
    p = subprocess.run([sys.executable, SCRIPT, "--xlsx", str(path), "--load-id", "T1", "--out", str(tmp_path / "o")],
                       capture_output=True, text=True)
    assert p.returncode == 2
