-- Q: How did donations in 2025 split by donor age band?
-- Age band is the payer's age on the receipt date, in GivePlease's bands.
SELECT
  age_band_at_payment,
  COUNT(DISTINCT payer_code) AS donors,
  COUNT(*) AS receipts,
  ROUND(SUM(amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2025 AND is_identified_payer
GROUP BY age_band_at_payment
ORDER BY age_band_at_payment
