-- Q: What percentage of total annual collections comes from each age band, including unknown ages?
WITH t AS (
  SELECT year, COALESCE(age_band_at_payment, 'Unknown') AS band, SUM(amount) AS amt
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year >= 2019
  GROUP BY year, band
)
SELECT
  CAST(year AS STRING) AS `Year`,
  band AS `Age Group`,
  ROUND(amt, 2) AS `Total SGD`,
  ROUND(100 * amt / SUM(amt) OVER (PARTITION BY year), 2) AS `Share %`
FROM t
ORDER BY year, band
