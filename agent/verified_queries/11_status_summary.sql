-- Q: How many receipts were voided or refunded each year?
SELECT year, status, is_counted, COUNT(*) AS receipts, ROUND(SUM(amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_receipt_status`
GROUP BY year, status, is_counted
ORDER BY year, receipts DESC
