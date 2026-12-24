-- Q: How did donations split by collection channel each year?
-- Pre-aggregate first: with `Year` cast to text, PARTITION BY year clashes with the alias.
WITH t AS (
  SELECT year, channel, COUNT(*) AS receipts, SUM(amount) AS amt
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year >= 2019
  GROUP BY year, channel
)
SELECT
  CAST(year AS STRING) AS `Year`,
  channel AS `Channel`,
  receipts AS `Receipts`,
  ROUND(amt, 2) AS `Total SGD`,
  ROUND(100 * amt / SUM(amt) OVER (PARTITION BY year), 2) AS `Share %`
FROM t
ORDER BY t.year, amt DESC
