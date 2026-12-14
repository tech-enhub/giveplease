-- Q: How did donations in 2025 split by donor age band?
SELECT p.age_band, COUNT(DISTINCT d.payer_code) AS donors, ROUND(SUM(d.amount), 2) AS total_sgd
FROM `{{PROJECT_ID}}.gp_curated.v_donations` AS d
JOIN `{{PROJECT_ID}}.gp_curated.v_payers` AS p USING (payer_code)
WHERE d.year = 2025 AND NOT d.is_guest_payer
GROUP BY p.age_band
ORDER BY p.age_band
