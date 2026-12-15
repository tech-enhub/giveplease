-- Q: Using two consecutive complete years without payment as the inactivity rule, show the number and percentage of payers who became inactive by assessment year.
-- Assessment year T: payers active in T-2 with no payment in T-1 and T. Complete years only.
SELECT
  year + 2 AS assessment_year,
  COUNT(*) AS active_payers_two_years_before,
  COUNTIF(NOT paid_in_next_two_years) AS became_inactive,
  ROUND(100 * COUNTIF(NOT paid_in_next_two_years) / COUNT(*), 2) AS became_inactive_pct
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
WHERE is_complete_year
  AND year + 2 <= (SELECT MAX(year) FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` WHERE is_complete_year)
GROUP BY year
ORDER BY assessment_year
