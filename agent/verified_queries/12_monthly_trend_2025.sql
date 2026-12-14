-- Q: Show the monthly donation trend for 2025.
SELECT month, COUNT(*) AS receipts, ROUND(SUM(amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2025
GROUP BY month
ORDER BY month
