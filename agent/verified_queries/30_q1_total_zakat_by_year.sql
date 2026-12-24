-- Q: Show total Zakat collections for each year, with the percentage change from the previous year.
WITH y AS (
  SELECT year, is_complete_year,
    SUM(IF(donation_category IN ('Fitrah', 'Zakat Harta')
        OR (is_multi_type AND ('FITRAH' IN UNNEST(donation_types) OR 'HARTA' IN UNNEST(donation_types))), amount, 0)) AS zakat
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year >= 2019
  GROUP BY year, is_complete_year
),
z AS (
  SELECT year, is_complete_year, zakat, zakat / LAG(zakat) OVER (ORDER BY year) - 1 AS chg FROM y
)
SELECT CAST(year AS STRING) AS `Year`, IF(is_complete_year, 'Full year', 'Partial year') AS `Year Type`,
  ROUND(zakat, 2) AS `Total Zakat SGD`, ROUND(100 * chg, 2) AS `Change %`
FROM z
WHERE year >= 2020
ORDER BY year
