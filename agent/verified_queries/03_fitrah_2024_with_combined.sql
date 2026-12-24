-- Q: How much zakat fitrah was collected in 2024?
SELECT
  ROUND(SUM(IF(donation_category = 'Fitrah', amount, 0)), 2) AS `Fitrah Only SGD`,
  COUNTIF(donation_category = 'Fitrah') AS `Fitrah Only Receipts`,
  ROUND(SUM(IF(is_multi_type AND 'FITRAH' IN UNNEST(donation_types), amount, 0)), 2) AS `Combined Receipts SGD`,
  COUNTIF(is_multi_type AND 'FITRAH' IN UNNEST(donation_types)) AS `Combined Receipts`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2024
