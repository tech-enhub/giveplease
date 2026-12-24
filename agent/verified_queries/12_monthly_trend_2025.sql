-- Q: Show the monthly donation trend for 2025.
-- Pre-aggregate first: the `Month` label clashes with the month column in GROUP BY.
WITH t AS (
  SELECT month, COUNT(*) AS receipts, SUM(amount) AS amt
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year = 2025
  GROUP BY month
)
SELECT
  EXTRACT(MONTH FROM PARSE_DATE('%Y-%m', t.month)) AS `Month Number`,
  FORMAT_DATE('%b', PARSE_DATE('%Y-%m', t.month)) AS `Month`,
  receipts AS `Receipts`,
  ROUND(amt, 2) AS `Total SGD`
FROM t
ORDER BY t.month
