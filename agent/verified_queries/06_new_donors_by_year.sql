-- Q: How many new donors were there each year?
WITH first_gift AS (
  SELECT payer_code, MIN(year) AS first_year
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE is_identified_payer
  GROUP BY payer_code
)
SELECT CAST(first_year AS STRING) AS `Year`, COUNT(*) AS `New Donors`
FROM first_gift
WHERE first_year >= 2020
GROUP BY first_year
ORDER BY first_year
