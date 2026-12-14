-- Q: Give me the payer codes who paid fitrah in 2025.
WITH fitrah AS (
  SELECT
    payer_code,
    SUM(IF(donation_category = 'Fitrah', amount, 0)) AS fitrah_only_sgd,
    SUM(IF(is_multi_type, amount, 0)) AS combined_incl_fitrah_sgd
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year = 2025 AND 'FITRAH' IN UNNEST(donation_types)
    AND NOT is_guest_payer AND payer_code IS NOT NULL
  GROUP BY payer_code
)
SELECT
  payer_code,
  ROUND(fitrah_only_sgd, 2) AS fitrah_only_sgd,
  ROUND(combined_incl_fitrah_sgd, 2) AS combined_incl_fitrah_sgd,
  COUNT(*) OVER () AS payers_in_total
FROM fitrah
ORDER BY fitrah_only_sgd + combined_incl_fitrah_sgd DESC, payer_code
LIMIT 100
