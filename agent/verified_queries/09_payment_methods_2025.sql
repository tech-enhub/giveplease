-- Q: Which payment methods were used in 2025?
SELECT payment_mode_name, COUNT(*) AS receipts, ROUND(SUM(amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2025
GROUP BY payment_mode_name
ORDER BY total_sgd DESC
