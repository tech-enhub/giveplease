-- Q: For payers who were aged 51-60 in 2020, track the same group's annual collections and active payer counts through later years.
WITH cohort AS (
  SELECT payer_key
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
  WHERE year = 2020 AND age_band_in_year = '51-60'
)
SELECT
  y.year,
  y.is_complete_year,
  COUNT(*) AS active_payers,
  ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM cohort), 2) AS pct_of_cohort_active,
  SUM(y.receipts) AS receipts,
  ROUND(SUM(y.amount), 2) AS total_sgd,
  ROUND(AVG(y.amount), 2) AS avg_sgd_per_active_payer
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS y
JOIN cohort USING (payer_key)
WHERE y.year >= 2020
GROUP BY y.year, y.is_complete_year
ORDER BY y.year
