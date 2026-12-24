-- Q: Show the number of payment transactions and the number of unique identifiable payers for each year.
SELECT
  CAST(year AS STRING) AS `Year`,
  IF(is_complete_year, 'Full year', 'Partial year') AS `Year Type`,
  COUNT(*) AS `Transactions`,
  COUNT(DISTINCT IF(is_identified_payer, payer_code, NULL)) AS `Identifiable Donors`,
  COUNTIF(NOT is_identified_payer) AS `Transactions without an Identifiable Donor`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year >= 2019
GROUP BY year, is_complete_year
ORDER BY year
