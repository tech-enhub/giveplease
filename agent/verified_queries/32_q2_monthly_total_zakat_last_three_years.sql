-- Q: Compare monthly total Zakat collections across the last three years, using the same completed months for each year.
-- Total Zakat = Fitrah only + Zakat Harta only + combined receipts that include either, each receipt once.
-- Months are limited to the last completed month of the latest year (data to 7 Dec 2026, so Jan to Nov).
WITH lim AS (
  SELECT MAX(year) AS last_year,
    EXTRACT(MONTH FROM DATE_SUB(DATE_TRUNC(DATE_ADD(MAX(receipt_date), INTERVAL 1 DAY), MONTH), INTERVAL 1 DAY)) AS last_month
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
),
t AS (
  SELECT d.year, EXTRACT(MONTH FROM PARSE_DATE('%Y-%m', d.month)) AS m,
    SUM(IF(d.donation_category IN ('Fitrah', 'Zakat Harta')
        OR (d.is_multi_type AND ('FITRAH' IN UNNEST(d.donation_types) OR 'HARTA' IN UNNEST(d.donation_types))), d.amount, 0)) AS zakat
  FROM `{{PROJECT_ID}}.gp_curated.v_donations` AS d CROSS JOIN lim
  WHERE d.year BETWEEN lim.last_year - 2 AND lim.last_year
  GROUP BY d.year, m
)
SELECT CAST(t.year AS STRING) AS `Year`,
  t.m AS `Month Number`,
  FORMAT_DATE('%b', DATE(2000, t.m, 1)) AS `Month`,
  ROUND(t.zakat, 2) AS `Total Zakat SGD`
FROM t CROSS JOIN lim
WHERE t.m <= lim.last_month
ORDER BY t.year, t.m
