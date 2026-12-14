-- One row per counted donation receipt. Business rules live here, once:
--   * only status Completed or Open counts as money received (GivePlease, 11 Dec 2026)
--   * NORMAL in donation_type is the AXS surcharge line, not a donation type
--   * receipts with two or more donation types keep one amount and show as 'Multiple'
--   * MUIT000000000 is a shared guest payer code, flagged so it is left out of donor counts
-- No personal columns (on_behalf_of, gender, birth dates) and no load-trace columns.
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
)
SELECT
  receipt_no,
  receipt_date,
  EXTRACT(YEAR FROM receipt_date) AS year,
  FORMAT_DATE('%Y-%m', receipt_date) AS month,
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
  on_behalf_category,
  payer_code,
  IFNULL(payer_code = 'MUIT000000000', FALSE) AS is_guest_payer,
  is_iras_deduction
FROM r
