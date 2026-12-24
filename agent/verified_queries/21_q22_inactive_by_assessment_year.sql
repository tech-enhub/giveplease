-- Q: Using two consecutive complete years without payment as the inactivity rule, show the number and percentage of payers who became inactive by assessment year.
SELECT
  CAST(year + 2 AS STRING) AS `Assessment Year`,
  COUNT(*) AS `Active Donors Two Years Before`,
  COUNTIF(NOT paid_in_next_two_years) AS `Became Inactive`,
  ROUND(100 * COUNTIF(NOT paid_in_next_two_years) / COUNT(*), 2) AS `Became Inactive %`
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
WHERE is_complete_year
  AND year + 2 <= (SELECT MAX(year) FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` WHERE is_complete_year)
GROUP BY year
ORDER BY year
