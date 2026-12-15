-- Q: For each annual payer group with sufficient follow-up data, what percentage paid again in the following year, and what percentage made no payment in either of the next two years?
SELECT
  year AS cohort_year,
  COUNT(*) AS active_payers,
  COUNTIF(paid_next_year) AS paid_next_year,
  ROUND(100 * COUNTIF(paid_next_year) / COUNT(*), 2) AS paid_next_year_pct,
  COUNTIF(NOT paid_in_next_two_years) AS no_payment_next_two_years,
  ROUND(100 * COUNTIF(NOT paid_in_next_two_years) / COUNT(*), 2) AS no_payment_next_two_years_pct
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
WHERE is_complete_year
  AND year + 2 <= (SELECT MAX(year) FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` WHERE is_complete_year)
GROUP BY year
ORDER BY cohort_year
