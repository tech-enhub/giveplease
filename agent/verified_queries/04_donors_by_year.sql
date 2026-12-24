-- Q: How many donors gave each year?
SELECT CAST(year AS STRING) AS `Year`,
  COUNT(DISTINCT IF(is_identified_payer, payer_code, NULL)) AS `Identifiable Donors`,
  COUNTIF(is_guest_payer) AS `Guest Receipts`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year
ORDER BY year
