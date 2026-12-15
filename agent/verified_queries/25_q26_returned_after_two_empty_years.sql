-- Q: How many payers returned after at least two consecutive complete years without payment, and how much did they contribute when they returned?
-- Starts three years after the first complete year, so the empty years lie inside the data. The latest year may be partial (see is_complete_year).
SELECT
  year AS return_year,
  is_complete_year,
  COUNT(*) AS returned_payers,
  ROUND(SUM(amount), 2) AS total_sgd_in_return_year,
  ROUND(AVG(amount), 2) AS avg_sgd_per_returned_payer
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
WHERE empty_years_before >= 2
  AND year >= (SELECT MIN(year) FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` WHERE is_complete_year) + 3
GROUP BY year, is_complete_year
ORDER BY return_year
