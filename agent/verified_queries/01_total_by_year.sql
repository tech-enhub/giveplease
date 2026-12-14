-- Q: What was the total amount donated each year?
SELECT year, COUNT(*) AS receipts, ROUND(SUM(amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year
ORDER BY year
