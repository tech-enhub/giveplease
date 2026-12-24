-- Q: Project collections from the existing identifiable payer base for the next five years, assuming no new payers.
-- Method: start from the identifiable payers of the latest full year, by age group. Each year a share of
-- them keeps paying (the age group's average yearly retention, 2020 to the year before the latest full
-- year) and their average gift grows by the age group's average yearly gift growth (2020 onwards).
-- Low/High use the age group's lowest and highest yearly retention. Payers moving into an older age
-- group are not modelled. No new payers are added. The first row is the actual base year.
WITH last AS (
  SELECT MAX(year) AS ly FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` WHERE is_complete_year
),
r AS (
  SELECT p.age_band_in_year AS band, p.year, COUNTIF(p.paid_next_year) / COUNT(*) AS ret
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS p CROSS JOIN last
  WHERE p.is_complete_year AND p.year BETWEEN 2020 AND last.ly - 1
  GROUP BY band, p.year
),
rs AS (
  SELECT band, AVG(ret) AS r_avg, MIN(ret) AS r_min, MAX(ret) AS r_max FROM r GROUP BY band
),
gift AS (
  SELECT p.age_band_in_year AS band, p.year, AVG(p.amount) AS avg_gift
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS p CROSS JOIN last
  WHERE p.is_complete_year AND p.year BETWEEN 2020 AND last.ly
  GROUP BY band, p.year
),
gg AS (
  SELECT band, AVG(gr) AS g
  FROM (SELECT band, avg_gift / LAG(avg_gift) OVER (PARTITION BY band ORDER BY year) - 1 AS gr FROM gift)
  WHERE gr IS NOT NULL
  GROUP BY band
),
base AS (
  SELECT p.age_band_in_year AS band, COUNT(*) AS n0, AVG(p.amount) AS a0
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS p CROSS JOIN last
  WHERE p.year = last.ly
  GROUP BY band
),
proj AS (
  SELECT last.ly AS yr, SUM(n0) AS payers, SUM(n0 * a0) AS f, SUM(n0 * a0) AS lo, SUM(n0 * a0) AS hi
  FROM base CROSS JOIN last
  GROUP BY yr
  UNION ALL
  SELECT last.ly + h AS yr,
    SUM(n0 * POW(r_avg, h)),
    SUM(n0 * POW(r_avg, h) * a0 * POW(1 + g, h)),
    SUM(n0 * POW(r_min, h) * a0 * POW(1 + g, h)),
    SUM(n0 * POW(r_max, h) * a0 * POW(1 + g, h))
  FROM base JOIN rs USING (band) JOIN gg USING (band)
    CROSS JOIN last CROSS JOIN UNNEST(GENERATE_ARRAY(1, 5)) AS h
  GROUP BY yr
)
SELECT CAST(yr AS STRING) AS `Year`,
  CAST(ROUND(payers) AS INT64) AS `Payers Left`,
  ROUND(f, 2) AS `Forecast SGD`,
  ROUND(lo, 2) AS `Low SGD`,
  ROUND(hi, 2) AS `High SGD`
FROM proj
ORDER BY yr
