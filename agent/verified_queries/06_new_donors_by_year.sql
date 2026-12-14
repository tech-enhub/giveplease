-- Q: How many new donors were there each year?
WITH first_gift AS (
  SELECT payer_code, MIN(year) AS first_year
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE NOT is_guest_payer AND payer_code IS NOT NULL
  GROUP BY payer_code
)
SELECT first_year AS year, COUNT(*) AS new_donors
FROM first_gift
WHERE first_year >= 2020
GROUP BY first_year
ORDER BY first_year
