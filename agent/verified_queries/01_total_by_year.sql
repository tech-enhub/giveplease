-- Q: What was the total amount donated each year?
SELECT CAST(year AS STRING) AS `Year`, COUNT(*) AS `Receipts`, ROUND(SUM(amount), 2) AS `Total SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year
ORDER BY year
