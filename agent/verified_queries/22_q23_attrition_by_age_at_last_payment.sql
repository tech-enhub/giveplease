-- Q: Which age bands have the highest two-year attrition rates, using age at the payer's last recorded payment?
-- Latest assessment year: payers active two complete years before, by age band at their last payment that year.
WITH m AS (
  SELECT MAX(year) AS assessment_year
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
  WHERE is_complete_year
)
SELECT
  m.assessment_year,
  y.age_band_at_last_payment,
  COUNT(*) AS active_payers,
  COUNTIF(NOT y.paid_in_next_two_years) AS became_inactive,
  ROUND(100 * COUNTIF(NOT y.paid_in_next_two_years) / COUNT(*), 2) AS attrition_pct
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS y
CROSS JOIN m
WHERE y.year = m.assessment_year - 2
GROUP BY m.assessment_year, y.age_band_at_last_payment
ORDER BY attrition_pct DESC
