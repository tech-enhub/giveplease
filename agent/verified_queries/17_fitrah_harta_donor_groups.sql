-- Q: How many donors paid fitrah only, zakat harta only, or both, in 2025?
WITH per_payer AS (
  SELECT
    payer_code,
    LOGICAL_OR('FITRAH' IN UNNEST(donation_types)) AS paid_fitrah,
    LOGICAL_OR('HARTA' IN UNNEST(donation_types)) AS paid_harta,
    SUM(amount) AS total_sgd
  FROM `{{PROJECT_ID}}.gp_curated.v_donations`
  WHERE year = 2025 AND NOT is_guest_payer AND payer_code IS NOT NULL
  GROUP BY payer_code
)
SELECT
  CASE
    WHEN paid_fitrah AND paid_harta THEN 'Both fitrah and zakat harta'
    WHEN paid_fitrah THEN 'Fitrah only'
    WHEN paid_harta THEN 'Zakat harta only'
  END AS donor_group,
  COUNT(*) AS donors,
  ROUND(SUM(total_sgd), 2) AS total_sgd_all_their_gifts
FROM per_payer
WHERE paid_fitrah OR paid_harta
GROUP BY donor_group
ORDER BY donor_group
