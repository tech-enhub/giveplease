-- Q: How did donations split by collection channel each year?
SELECT year, channel, COUNT(*) AS receipts, ROUND(SUM(amount), 2) AS total_sgd,
  ROUND(100 * SUM(amount) / SUM(SUM(amount)) OVER (PARTITION BY year), 2) AS share_pct
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
GROUP BY year, channel
ORDER BY year, total_sgd DESC
