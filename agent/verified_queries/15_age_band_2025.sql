-- Q: How did donations in 2025 split by donor age band?
SELECT
  age_band_at_payment AS `Age Group at Payment`,
  COUNT(DISTINCT payer_code) AS `Donors`,
  COUNT(*) AS `Receipts`,
  ROUND(SUM(amount), 2) AS `Total SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2025 AND is_identified_payer
GROUP BY age_band_at_payment
ORDER BY age_band_at_payment
