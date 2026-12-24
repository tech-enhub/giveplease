-- Q: How many payers returned after at least two consecutive complete years without payment, and how much did they contribute when they returned?
SELECT
  CAST(year AS STRING) AS `Return Year`,
  IF(is_complete_year, 'Full year', 'Partial year') AS `Year Type`,
  COUNT(*) AS `Returning Donors`,
  ROUND(SUM(amount), 2) AS `Total in Return Year SGD`,
  ROUND(AVG(amount), 2) AS `Average per Returning Donor SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
WHERE empty_years_before >= 2
  AND year >= (SELECT MIN(year) FROM `{{PROJECT_ID}}.gp_curated.v_payer_year` WHERE is_complete_year) + 3
GROUP BY year, is_complete_year
ORDER BY year
