-- Q: How has the average annual contribution per identifiable payer changed over the last five years?
-- Last five full years only; the first year has no change figure.
WITH y AS (
  SELECT year,
    SUM(IF(is_identified_payer, amount, 0)) AS amt,
    COUNT(DISTINCT IF(is_identified_payer, payer_code, NULL)) AS donors
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE is_complete_year
  GROUP BY year
),
l AS (
  SELECT year, donors, amt / donors AS avg_d
  FROM y
  WHERE year > (SELECT MAX(year) FROM y) - 5
)
SELECT CAST(year AS STRING) AS `Year`,
  donors AS `Identifiable Donors`,
  ROUND(avg_d, 2) AS `Average per Donor SGD`,
  ROUND(100 * (avg_d / LAG(avg_d) OVER (ORDER BY year) - 1), 2) AS `Change %`
FROM l
ORDER BY year
