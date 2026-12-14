-- Q: How many donors gave each year?
SELECT year,
  COUNT(DISTINCT IF(NOT is_guest_payer, payer_code, NULL)) AS identified_donors,
  COUNTIF(is_guest_payer) AS guest_receipts
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year
ORDER BY year
