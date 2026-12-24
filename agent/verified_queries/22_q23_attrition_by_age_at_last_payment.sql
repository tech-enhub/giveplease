-- Q: Which age bands have the highest two-year attrition rates, using age at the payer's last recorded payment?
WITH m AS (
  SELECT MAX(year) AS assessment_year
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
  WHERE is_complete_year
)
SELECT
  CAST(m.assessment_year AS STRING) AS `Assessment Year`,
  y.age_band_at_last_payment AS `Age Group at Last Payment`,
  COUNT(*) AS `Active Donors`,
  COUNTIF(NOT y.paid_in_next_two_years) AS `Became Inactive`,
  ROUND(100 * COUNTIF(NOT y.paid_in_next_two_years) / COUNT(*), 2) AS `Attrition Rate %`
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS y
CROSS JOIN m
WHERE y.year = m.assessment_year - 2
GROUP BY m.assessment_year, y.age_band_at_last_payment
ORDER BY `Attrition Rate %` DESC
