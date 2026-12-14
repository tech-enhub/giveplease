-- Q: How much zakat fitrah was collected in 2024?
SELECT
  ROUND(SUM(IF(donation_category = 'Fitrah', amount, 0)), 2) AS fitrah_only_sgd,
  COUNTIF(donation_category = 'Fitrah') AS fitrah_only_receipts,
  ROUND(SUM(IF(is_multi_type AND 'FITRAH' IN UNNEST(donation_types), amount, 0)), 2) AS combined_receipts_sgd,
  COUNTIF(is_multi_type AND 'FITRAH' IN UNNEST(donation_types)) AS combined_receipts
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2024
