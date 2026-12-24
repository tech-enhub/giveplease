-- Q: How up to date is the data?
SELECT FORMAT_DATE('%d %b %Y', MIN(receipt_date)) AS `First Receipt`, FORMAT_DATE('%d %b %Y', MAX(receipt_date)) AS `Latest Receipt`, COUNT(*) AS `Counted Receipts`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
