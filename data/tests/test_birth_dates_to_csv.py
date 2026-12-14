"""Trap tests for scripts/birth_dates_to_csv.py. Run from data/: python3 -m pytest -q tests/"""
import csv, gzip, json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "..", "scripts", "birth_dates_to_csv.py")
H = ["PayerCode", "CountryCode", "Gender", "BirthDay"]


def run(tmp_path, rows, header=H, extra=()):
    src = tmp_path / "dob.csv"
    with open(src, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(header)
        w.writerows(rows)
    out = tmp_path / "out"
    p = subprocess.run([sys.executable, SCRIPT, "--csv", str(src), "--load-id", "T1", "--out", str(out),
                        "--as-of", "2026-12-14", *extra], capture_output=True, text=True)
    man = json.load(open(out / "T1" / "manifest.json"))
    f = out / "T1" / "payer_birth_dates.csv.gz"
    data = {r["payer_code"]: r for r in csv.DictReader(gzip.open(f, "rt"))} if f.exists() else {}
    return p.returncode, man, data


def test_valid_and_statuses(tmp_path):
    rc, man, d = run(tmp_path, [
        ["0000000001", "Singapore", "F", "1981-09-14"],
        ["EHQ1", "", "", "1753-01-01"],
        ["EHQ2", "", "", "1900-01-01"],
        ["EHQ3", "", "", "2024-05-01"],
        ["EHQ4", "", "", "1910-01-01"],
        ["EHQ5", "", "", "2027-01-01"],
        ["EHQ6", "", "", "14/09/1981"],
        ["EHQ7", "", "", "2023-02-30"],
    ])
    assert rc == 0
    assert d["0000000001"]["birth_date"] == "1981-09-14" and d["0000000001"]["birth_date_status"] == "valid"
    assert d["EHQ1"]["birth_date_status"] == "placeholder" and d["EHQ1"]["birth_date"] == ""
    assert d["EHQ2"]["birth_date_status"] == "placeholder"
    assert d["EHQ3"]["birth_date_status"] == "implausible"
    assert d["EHQ4"]["birth_date_status"] == "implausible"
    assert d["EHQ5"]["birth_date_status"] == "invalid"
    assert d["EHQ6"]["birth_date_status"] == "invalid"
    assert d["EHQ7"]["birth_date_status"] == "invalid"
    assert man["status"] == {"valid": 1, "placeholder": 2, "implausible": 2, "invalid": 3}


def test_leading_zeros_kept(tmp_path):
    rc, _, d = run(tmp_path, [["0000000002", "", "", "1969-04-02"]])
    assert rc == 0 and "0000000002" in d


def test_age_boundaries(tmp_path):
    rc, _, d = run(tmp_path, [["A10", "", "", "2016-12-14"], ["A9", "", "", "2016-12-15"],
                              ["A110", "", "", "1916-12-14"], ["A111", "", "", "1915-12-14"]])
    assert d["A10"]["birth_date_status"] == "valid" and d["A9"]["birth_date_status"] == "implausible"
    assert d["A110"]["birth_date_status"] == "valid" and d["A111"]["birth_date_status"] == "implausible"


def test_gender_and_country_not_output(tmp_path):
    rc, _, d = run(tmp_path, [["P1", "Singapore", "M", "1980-01-02"]])
    assert set(d["P1"]) == {"payer_code", "birth_date", "birth_date_raw", "birth_date_status",
                            "_source_file", "_source_row", "_load_id"}


def test_duplicate_code_fails(tmp_path):
    rc, man, d = run(tmp_path, [["P1", "", "", "1980-01-02"], ["P1", "", "", "1981-01-02"]])
    assert rc == 2 and not d and "duplicate" in man["problems"][0]


def test_blank_code_fails(tmp_path):
    rc, man, _ = run(tmp_path, [[" ", "", "", "1980-01-02"]])
    assert rc == 2


def test_header_drift_fails(tmp_path):
    rc, man, _ = run(tmp_path, [["P1", "", "", "1980-01-02"]], header=["Code", "CountryCode", "Gender", "BirthDay"])
    assert rc == 2 and "header" in man["problems"][0]


def test_expect_rows(tmp_path):
    rc, man, _ = run(tmp_path, [["P1", "", "", "1980-01-02"]], extra=("--expect-rows", "2"))
    assert rc == 2


def test_default_date_spike_warns(tmp_path):
    rows = [[f"M{i}", "", "", "1967-10-20"] for i in range(300)]
    rc, man, _ = run(tmp_path, rows)
    assert rc == 0 and any("1967-10-20" in w for w in man["warnings"])


def test_blank_lines_skipped(tmp_path):
    rc, man, d = run(tmp_path, [["P1", "", "", "1980-01-02"], ["", "", "", ""]])
    assert rc == 0 and man["rows"] == 1
