-- Q: What share of 2024 donors gave again in 2025?
WITH y AS (
  SELECT DISTINCT payer_code, year
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE NOT is_guest_payer AND payer_code IS NOT NULL AND year IN (2024, 2025)
)
SELECT
  COUNTIF(year = 2024) AS donors_2024,
  COUNTIF(year = 2024 AND payer_code IN (SELECT payer_code FROM y WHERE year = 2025)) AS returned_2025,
  ROUND(100 * COUNTIF(year = 2024 AND payer_code IN (SELECT payer_code FROM y WHERE year = 2025))
    / COUNTIF(year = 2024), 2) AS retention_pct
FROM y
