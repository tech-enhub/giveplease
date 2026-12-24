-- Q: Which payment methods were used in 2025?
SELECT payment_mode_name AS `Payment Method`, COUNT(*) AS `Receipts`, ROUND(SUM(amount), 2) AS `Total SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2025
GROUP BY payment_mode_name
ORDER BY `Total SGD` DESC
