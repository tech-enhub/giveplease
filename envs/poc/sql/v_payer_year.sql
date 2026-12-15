-- One row per identified payer per year in which they made a counted payment. Built on
-- v_donations, so its business rules apply. For cohort, retention, attrition and return
-- questions, and for questions by single age.
-- The payer is shown only as payer_key, a number that stands for the payer code, so a single
-- age never sits next to a payer code. Ages: age_in_year is the age reached during the year
-- (year minus birth year); age_at_last_payment_in_year is the age on the payer's last receipt
-- of that year. Ages outside 10 to 110 are left empty. No birth dates.
WITH b AS (
  SELECT
    payers.payer_code,
    payers.payer_type,
    IF(
      fix.payer_code IS NOT NULL,
      fix.birth_date,
      IF(payers.birth_date_status = 'valid', payers.birth_date, NULL)
    ) AS bd
  FROM `${project_id}.gp_raw.payers` AS payers
  LEFT JOIN `${project_id}.gp_raw.payer_birth_dates` AS fix
    USING (payer_code)
  WHERE TRUE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY payers.payer_code) = 1
),
py AS (
  SELECT
    payer_code,
    year,
    LOGICAL_AND(is_complete_year) AS is_complete_year,
    COUNT(*) AS receipts,
    SUM(amount) AS amount,
    MAX(receipt_date) AS last_receipt_date
  FROM `${project_id}.gp_curated.v_donations`
  WHERE is_identified_payer
  GROUP BY payer_code, year
),
s AS (
  SELECT
    py.*,
    LAG(year) OVER w AS previous_payment_year,
    LEAD(year) OVER w AS next_payment_year,
    MIN(year) OVER (PARTITION BY payer_code) AS first_payment_year,
    MAX(year) OVER (PARTITION BY payer_code) AS last_payment_year
  FROM py
  WINDOW w AS (PARTITION BY payer_code ORDER BY year)
),
a AS (
  SELECT
    s.*,
    b.payer_type,
    s.year - EXTRACT(YEAR FROM b.bd) AS age_y,
    DATE_DIFF(s.last_receipt_date, b.bd, YEAR)
      - IF(FORMAT_DATE('%m%d', b.bd) > FORMAT_DATE('%m%d', s.last_receipt_date), 1, 0) AS age_last
  FROM s
  LEFT JOIN b
    USING (payer_code)
)
SELECT
  FARM_FINGERPRINT(CONCAT('gp-payer-', payer_code)) AS payer_key,
  year,
  is_complete_year,
  IFNULL(payer_type, 'Unknown') AS payer_type,
  receipts,
  amount,
  first_payment_year,
  last_payment_year,
  previous_payment_year,
  next_payment_year,
  year = first_payment_year AS is_first_year,
  IFNULL(previous_payment_year = year - 1, FALSE) AS paid_previous_year,
  IFNULL(next_payment_year = year + 1, FALSE) AS paid_next_year,
  IFNULL(next_payment_year <= year + 2, FALSE) AS paid_in_next_two_years,
  year - previous_payment_year - 1 AS empty_years_before,
  IF(age_y BETWEEN 10 AND 110, age_y, NULL) AS age_in_year,
  CASE
    WHEN age_y IS NULL OR age_y < 10 OR age_y > 110 THEN 'Unknown'
    WHEN age_y <= 20 THEN '20 and below'
    WHEN age_y <= 30 THEN '21-30'
    WHEN age_y <= 40 THEN '31-40'
    WHEN age_y <= 50 THEN '41-50'
    WHEN age_y <= 60 THEN '51-60'
    ELSE '61 and above'
  END AS age_band_in_year,
  IF(age_last BETWEEN 10 AND 110, age_last, NULL) AS age_at_last_payment_in_year,
  CASE
    WHEN age_last IS NULL OR age_last < 10 OR age_last > 110 THEN 'Unknown'
    WHEN age_last <= 20 THEN '20 and below'
    WHEN age_last <= 30 THEN '21-30'
    WHEN age_last <= 40 THEN '31-40'
    WHEN age_last <= 50 THEN '41-50'
    WHEN age_last <= 60 THEN '51-60'
    ELSE '61 and above'
  END AS age_band_at_last_payment
FROM a
