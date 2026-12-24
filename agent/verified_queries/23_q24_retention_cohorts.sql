-- Q: For each annual payer group with sufficient follow-up data, what percentage paid again in the following year, and what percentage made no payment in either of the next two years?
SELECT
  CAST(year AS STRING) AS `Starting Year`,
  COUNT(*) AS `Active Donors`,
  COUNTIF(paid_next_year) AS `Gave Next Year`,
  ROUND(100 * COUNTIF(paid_next_year) / COUNT(*), 2) AS `Gave Next Year %`,
  COUNTIF(NOT paid_in_next_two_years) AS `No Gift in Next Two Years`,
  ROUND(100 * COUNTIF(NOT paid_in_next_two_years) / COUNT(*), 2) AS `No Gift in Next Two Years %`
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
WHERE is_complete_year
  AND year + 2 <= (SELECT MAX(year) FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` WHERE is_complete_year)
GROUP BY year
ORDER BY year
