-- Q: What was the average amount given per donor each year?
SELECT year,
  ROUND(SUM(IF(NOT is_guest_payer AND payer_code IS NOT NULL, amount, 0))
    / COUNT(DISTINCT IF(NOT is_guest_payer, payer_code, NULL)), 2) AS avg_sgd_per_identified_donor
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year
ORDER BY year
