-- Q: How much did newly inactive payers contribute in their last active year, broken down by age band?
WITH m AS (
  SELECT MAX(year) AS assessment_year
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
  WHERE is_complete_year
)
SELECT
  CAST(m.assessment_year AS STRING) AS `Assessment Year`,
  y.age_band_at_last_payment AS `Age Group at Last Payment`,
  COUNT(*) AS `Newly Inactive Donors`,
  ROUND(SUM(y.amount), 2) AS `Total in Last Active Year SGD`,
  ROUND(AVG(y.amount), 2) AS `Average per Donor SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` AS y
CROSS JOIN m
WHERE y.year = m.assessment_year - 2
  AND NOT y.paid_in_next_two_years
GROUP BY m.assessment_year, y.age_band_at_last_payment
ORDER BY `Total in Last Active Year SGD` DESC
