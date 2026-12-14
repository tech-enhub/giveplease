-- Q: How much was donated by donation type each year?
SELECT year, donation_category, COUNT(*) AS receipts, ROUND(SUM(amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year, donation_category
ORDER BY year, total_sgd DESC
