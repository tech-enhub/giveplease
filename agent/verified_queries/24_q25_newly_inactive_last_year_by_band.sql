-- Q: How much did newly inactive payers contribute in their last active year, broken down by age band?
-- Latest assessment year; band = age at the payer's last payment.
WITH m AS (
  SELECT MAX(year) AS assessment_year
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
  WHERE is_complete_year
)
SELECT
  m.assessment_year,
  y.age_band_at_last_payment,
  COUNT(*) AS newly_inactive_payers,
  ROUND(SUM(y.amount), 2) AS total_sgd_in_last_active_year,
  ROUND(AVG(y.amount), 2) AS avg_sgd_per_payer
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS y
CROSS JOIN m
WHERE y.year = m.assessment_year - 2
  AND NOT y.paid_in_next_two_years
GROUP BY m.assessment_year, y.age_band_at_last_payment
ORDER BY total_sgd_in_last_active_year DESC
