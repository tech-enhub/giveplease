-- Q: What was the average amount given per donor each year?
SELECT CAST(year AS STRING) AS `Year`,
  IF(LOGICAL_AND(is_complete_year), 'Full year', 'Partial year') AS `Year Type`,
  ROUND(SUM(IF(is_identified_payer, amount, 0))
    / COUNT(DISTINCT IF(is_identified_payer, payer_code, NULL)), 2) AS `Average per Donor SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year >= 2019
GROUP BY year
ORDER BY year
