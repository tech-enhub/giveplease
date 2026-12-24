-- Q: How much was donated by donation type each year?
SELECT CAST(year AS STRING) AS `Year`, donation_category AS `Donation Type`, COUNT(*) AS `Receipts`, ROUND(SUM(amount), 2) AS `Total SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year, donation_category
ORDER BY year, `Total SGD` DESC
