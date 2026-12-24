-- Q: For payers who were aged 51-60 in 2020, track the same group's annual collections and active payer counts through later years.
WITH cohort AS (
  SELECT payer_key
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
  WHERE year = 2020 AND age_band_in_year = '51-60'
),
t AS (
  SELECT y.year, y.is_complete_year, COUNT(*) AS active, SUM(y.receipts) AS receipts,
    SUM(y.amount) AS amt, AVG(y.amount) AS avg_amt
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS y
  JOIN cohort USING (payer_key)
  WHERE y.year >= 2020
  GROUP BY y.year, y.is_complete_year
)
SELECT
  CAST(t.year AS STRING) AS `Year`,
  IF(t.is_complete_year, 'Full year', 'Partial year') AS `Year Type`,
  active AS `Active Donors`,
  ROUND(100 * active / (SELECT COUNT(*) FROM cohort), 2) AS `Share of Group Still Giving %`,
  receipts AS `Receipts`,
  ROUND(amt, 2) AS `Total SGD`,
  ROUND(avg_amt, 2) AS `Average per Active Donor SGD`
FROM t
ORDER BY t.year
