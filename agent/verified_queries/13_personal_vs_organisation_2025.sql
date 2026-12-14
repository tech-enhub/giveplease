-- Q: How much came from personal donors versus organisations in 2025?
SELECT IFNULL(p.payer_type, 'Unknown') AS payer_type,
  COUNT(*) AS receipts, ROUND(SUM(d.amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_donations` AS d
LEFT JOIN `{{PROJECT_ID}}.gp_curated.v_payers` AS p USING (payer_code)
WHERE d.year = 2025 AND NOT d.is_guest_payer
GROUP BY payer_type
ORDER BY total_sgd DESC
