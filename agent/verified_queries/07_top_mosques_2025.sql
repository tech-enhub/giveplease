-- Q: Which mosques collected the most in 2025?
SELECT mosque_name AS `Mosque`, COUNT(*) AS `Receipts`, ROUND(SUM(amount), 2) AS `Total SGD`
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
WHERE year = 2025 AND mosque_name NOT IN ('ELECTRONIC HQ', 'MUIS MHQ')
GROUP BY mosque_name
ORDER BY `Total SGD` DESC
LIMIT 10
