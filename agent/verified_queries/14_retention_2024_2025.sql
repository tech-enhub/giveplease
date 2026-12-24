-- Q: What share of 2024 donors gave again in 2025?
WITH y AS (
  SELECT DISTINCT payer_code, year
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE is_identified_payer AND year IN (2024, 2025)
)
SELECT
  COUNTIF(year = 2024) AS `Donors in 2024`,
  COUNTIF(year = 2024 AND payer_code IN (SELECT payer_code FROM y WHERE year = 2025)) AS `Gave Again in 2025`,
  ROUND(100 * COUNTIF(year = 2024 AND payer_code IN (SELECT payer_code FROM y WHERE year = 2025))
    / COUNTIF(year = 2024), 2) AS `Retention %`
FROM y
