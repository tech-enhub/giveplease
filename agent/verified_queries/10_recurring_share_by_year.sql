-- Q: What share of donations came from recurring gifts each year?
SELECT year,
  ROUND(SUM(IF(is_recurring, amount, 0)), 2) AS recurring_sgd,
  ROUND(100 * SUM(IF(is_recurring, amount, 0)) / SUM(amount), 2) AS recurring_share_pct
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year >= 2024
GROUP BY year
ORDER BY year
