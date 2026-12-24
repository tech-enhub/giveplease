-- Q: Project yearly collections for the next five years.
-- Growth method: latest full year x average growth of the last three full years; Low/High from the min/max growth.
WITH y AS (
  SELECT year, SUM(amount) AS amt
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE is_complete_year
  GROUP BY year
),
g AS (SELECT year, amt, amt / LAG(amt) OVER (ORDER BY year) - 1 AS growth FROM y),
s AS (
  SELECT AVG(growth) AS avg_g, MIN(growth) AS min_g, MAX(growth) AS max_g
  FROM g
  WHERE year BETWEEN (SELECT MAX(year) FROM y) - 2 AND (SELECT MAX(year) FROM y)
),
b AS (SELECT year AS base_year, amt AS base_amt FROM y WHERE year = (SELECT MAX(year) FROM y))
SELECT
  CAST(b.base_year + h AS STRING) AS `Year`,
  ROUND(b.base_amt * POW(1 + s.avg_g, h), 2) AS `Forecast SGD`,
  ROUND(b.base_amt * POW(1 + s.min_g, h), 2) AS `Low SGD`,
  ROUND(b.base_amt * POW(1 + s.max_g, h), 2) AS `High SGD`,
  ROUND(100 * s.avg_g, 2) AS `Growth Used %`
FROM b CROSS JOIN s CROSS JOIN UNNEST(GENERATE_ARRAY(1, 5)) AS h
ORDER BY h
