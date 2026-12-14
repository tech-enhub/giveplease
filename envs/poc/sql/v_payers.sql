-- One row per payer. Gender and birth dates stay in gp_raw; only an age band is shown.
-- Birth date: the corrected file (gp_raw.payer_birth_dates, 14 Dec 2026) wins wherever it has the
-- payer; otherwise the original export's date is used when it was valid. Ages outside 10 to 110
-- show as Unknown.
WITH p AS (
  SELECT
    payers.*,
    IF(
      fix.payer_code IS NOT NULL,
      fix.birth_date,
      IF(payers.birth_date_status = 'valid', payers.birth_date, NULL)
    ) AS best_birth_date
  FROM `${project_id}.gp_raw.payers` AS payers
  LEFT JOIN `${project_id}.gp_raw.payer_birth_dates` AS fix
    USING (payer_code)
),
a AS (
  SELECT
    *,
    DATE_DIFF(CURRENT_DATE('Asia/Singapore'), best_birth_date, YEAR)
      - IF(FORMAT_DATE('%m%d', best_birth_date) > FORMAT_DATE('%m%d', CURRENT_DATE('Asia/Singapore')), 1, 0) AS age
  FROM p
)
SELECT
  payer_code,
  payer_type,
  country_code,
  is_deleted,
  payer_code = 'MUIT000000000' AS is_guest_payer,
  CASE
    WHEN age IS NULL OR age < 10 OR age > 110 THEN 'Unknown'
    WHEN age < 20 THEN '10-19'
    WHEN age < 30 THEN '20-29'
    WHEN age < 40 THEN '30-39'
    WHEN age < 50 THEN '40-49'
    WHEN age < 60 THEN '50-59'
    WHEN age < 70 THEN '60-69'
    ELSE '70 and over'
  END AS age_band
FROM a
