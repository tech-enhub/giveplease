-- Q: Among payers with reliable age data, how did the same individuals' annual contributions change as they moved from age 54 to 55 and then 56?
WITH t AS (
  SELECT payer_key, age_in_year, amount
  FROM `{{PROJECT_ID}}.gp_curated.v_payer_year`
  WHERE age_in_year IN (54, 55, 56) AND is_complete_year
),
same_payers AS (
  SELECT payer_key
  FROM t
  GROUP BY payer_key
  HAVING COUNT(DISTINCT age_in_year) = 3
)
SELECT
  age_in_year AS `Age`,
  COUNT(*) AS `Donors`,
  ROUND(SUM(amount), 2) AS `Total SGD`,
  ROUND(AVG(amount), 2) AS `Average per Donor SGD`,
  ROUND(APPROX_QUANTILES(amount, 2)[OFFSET(1)], 2) AS `Median per Donor SGD`
FROM t
JOIN same_payers USING (payer_key)
GROUP BY age_in_year
HAVING COUNT(*) >= 10
ORDER BY age_in_year
