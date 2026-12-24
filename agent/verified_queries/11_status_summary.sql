-- Q: How many receipts were voided or refunded each year?
SELECT CAST(year AS STRING) AS `Year`, status AS `Status`, IF(is_counted, 'Yes', 'No') AS `Counted in Totals`,
  COUNT(*) AS `Receipts`, ROUND(SUM(amount), 2) AS `Total SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_receipt_status`
WHERE year >= 2019
GROUP BY year, status, is_counted
ORDER BY year, `Receipts` DESC
