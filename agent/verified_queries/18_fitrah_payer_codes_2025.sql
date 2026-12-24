-- Q: Give me the payer codes who paid fitrah in 2025.
WITH fitrah AS (
  SELECT
    payer_code,
    SUM(IF(donation_category = 'Fitrah', amount, 0)) AS fitrah_only_sgd,
    SUM(IF(is_multi_type, amount, 0)) AS combined_incl_fitrah_sgd
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year = 2025 AND 'FITRAH' IN UNNEST(donation_types) AND is_identified_payer
  GROUP BY payer_code
)
SELECT
  payer_code AS `Payer Code`,
  ROUND(fitrah_only_sgd, 2) AS `Fitrah Only SGD`,
  ROUND(combined_incl_fitrah_sgd, 2) AS `Combined Receipts incl Fitrah SGD`,
  COUNT(*) OVER () AS `Payers in Total`
FROM fitrah
ORDER BY fitrah_only_sgd + combined_incl_fitrah_sgd DESC, payer_code
LIMIT 100
