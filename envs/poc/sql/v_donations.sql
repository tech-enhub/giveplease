-- One row per counted donation receipt. Business rules live here, once:
--   * only status Completed or Open counts as money received (GivePlease, 11 Dec 2026)
--   * NORMAL in donation_type is the AXS surcharge line, not a donation type
--   * receipts with two or more donation types keep one amount and show as 'Multiple'
--   * is_wakaf flags receipts with a Wakaf type, so totals can leave Wakaf out
--   * MUIT000000000 is a shared guest payer code, flagged so it is left out of donor counts
--   * a year is complete only when the data covers it from 1 Jan to 31 Dec
--   * age band at payment uses the payer's age on the receipt date, in GivePlease's bands
-- No personal columns (on_behalf_of, gender, birth dates, single ages) and no load-trace columns.
-- Birth date rule is the same as v_payers: the corrected file (14 Dec 2026) wins, otherwise the
-- original date when it was valid; ages outside 10 to 110 count as Unknown.
WITH r AS (
  SELECT
    *,
    ARRAY(
      SELECT TRIM(t)
      FROM UNNEST(SPLIT(donation_type, ',')) AS t
      WHERE TRIM(t) NOT IN ('', 'NORMAL')
    ) AS types
  FROM `${project_id}.gp_raw.receipts`
  WHERE status IN ('Completed', 'Open')
),
b AS (
  SELECT
    payers.payer_code,
    IF(
      fix.payer_code IS NOT NULL,
      fix.birth_date,
      IF(payers.birth_date_status = 'valid', payers.birth_date, NULL)
    ) AS bd
  FROM `${project_id}.gp_raw.payers` AS payers
  LEFT JOIN `${project_id}.gp_raw.payer_birth_dates` AS fix
    USING (payer_code)
  WHERE payers.payer_code != 'MUIT000000000'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY payers.payer_code) = 1
),
bounds AS (
  SELECT MIN(receipt_date) AS first_date, MAX(receipt_date) AS last_date
  FROM r
),
x AS (
  SELECT
    r.*,
    DATE_DIFF(r.receipt_date, b.bd, YEAR)
      - IF(FORMAT_DATE('%m%d', b.bd) > FORMAT_DATE('%m%d', r.receipt_date), 1, 0) AS age_paid
  FROM r
  LEFT JOIN b
    ON b.payer_code = r.payer_code
)
SELECT
  receipt_no,
  receipt_date,
  EXTRACT(YEAR FROM receipt_date) AS year,
  FORMAT_DATE('%Y-%m', receipt_date) AS month,
  (EXTRACT(YEAR FROM receipt_date) > EXTRACT(YEAR FROM bounds.first_date)
    OR bounds.first_date = DATE_TRUNC(receipt_date, YEAR))
  AND (EXTRACT(YEAR FROM receipt_date) < EXTRACT(YEAR FROM bounds.last_date)
    OR bounds.last_date = LAST_DAY(receipt_date, YEAR)) AS is_complete_year,
  status,
  amount,
  mosque_name,
  IFNULL(source_type, 'Unknown') AS channel,
  payment_mode_name,
  frequency,
  frequency != 'One Time' AS is_recurring,
  types AS donation_types,
  CASE
    WHEN ARRAY_LENGTH(types) = 0 THEN 'Unknown'
    WHEN ARRAY_LENGTH(types) > 1 THEN 'Multiple'
    ELSE CASE types[OFFSET(0)]
      WHEN 'FITRAH' THEN 'Fitrah'
      WHEN 'HARTA' THEN 'Zakat Harta'
      WHEN 'FIDYAH' THEN 'Fidyah'
      WHEN 'KAFFARAH' THEN 'Kaffarah'
      WHEN 'WAKAFILM' THEN 'Wakaf Ilmu'
      WHEN 'WAKAFWMS' THEN 'Wakaf WMS'
      ELSE types[OFFSET(0)]
    END
  END AS donation_category,
  IFNULL(donation_type LIKE '%NORMAL%', FALSE) AS has_surcharge,
  ARRAY_LENGTH(types) > 1 AS is_multi_type,
  -- Wakaf Ilmu and Wakaf WMS (alone or with other types). GivePlease's dashboard leaves
  -- Wakaf out of collection totals; checked on 18 days across 2023 to 2026 (31 Dec 2026).
  EXISTS (SELECT 1 FROM UNNEST(types) AS t WHERE t LIKE 'WAKAF%') AS is_wakaf,
  on_behalf_category,
  payer_code,
  IFNULL(payer_code = 'MUIT000000000', FALSE) AS is_guest_payer,
  IFNULL(payer_code IS NOT NULL AND payer_code != 'MUIT000000000', FALSE) AS is_identified_payer,
  CASE
    WHEN age_paid IS NULL OR age_paid < 10 OR age_paid > 110 THEN 'Unknown'
    WHEN age_paid <= 20 THEN '20 and below'
    WHEN age_paid <= 30 THEN '21-30'
    WHEN age_paid <= 40 THEN '31-40'
    WHEN age_paid <= 50 THEN '41-50'
    WHEN age_paid <= 60 THEN '51-60'
    ELSE '61 and above'
  END AS age_band_at_payment,
  is_iras_deduction
FROM x
CROSS JOIN bounds
