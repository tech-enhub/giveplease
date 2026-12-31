-- Q: Donor groups in 2025: how many donors gave only fitrah, only zakat harta, or both, across all their receipts in the year?
WITH per_payer AS (
  SELECT
    payer_code,
    LOGICAL_OR('FITRAH' IN UNNEST(donation_types)) AS paid_fitrah,
    LOGICAL_OR('HARTA' IN UNNEST(donation_types)) AS paid_harta,
    SUM(amount) AS total_sgd
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year = 2025 AND is_identified_payer
  GROUP BY payer_code
)
SELECT
  CASE
    WHEN paid_fitrah AND paid_harta THEN 'Both fitrah and zakat harta'
    WHEN paid_fitrah THEN 'Fitrah only'
    WHEN paid_harta THEN 'Zakat harta only'
  END AS `Donor Group`,
  COUNT(*) AS `Donors`,
  ROUND(SUM(total_sgd), 2) AS `Total of All Their Gifts SGD`
FROM per_payer
WHERE paid_fitrah OR paid_harta
GROUP BY `Donor Group`
ORDER BY `Donor Group`
