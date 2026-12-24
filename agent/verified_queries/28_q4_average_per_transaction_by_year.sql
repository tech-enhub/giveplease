-- Q: How has the average payment amount per transaction changed each year?
SELECT
  CAST(year AS STRING) AS `Year`,
  IF(is_complete_year, 'Full year', 'Partial year') AS `Year Type`,
  COUNT(*) AS `Receipts`,
  ROUND(SUM(amount), 2) AS `Total SGD`,
  ROUND(SUM(amount) / COUNT(*), 2) AS `Average SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year >= 2019
GROUP BY year, is_complete_year
ORDER BY year
