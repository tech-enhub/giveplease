-- Q: How much came from personal donors versus organisations in 2025?
SELECT IFNULL(p.payer_type, 'Unknown') AS `Donor Type`,
  COUNT(*) AS `Receipts`, ROUND(SUM(d.amount), 2) AS `Total SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations` AS d
LEFT JOIN `{{PROJECT_ID}}.gp_curated.v_payers` AS p USING (payer_code)
WHERE d.year = 2025 AND d.is_identified_payer
GROUP BY `Donor Type`
ORDER BY `Total SGD` DESC
