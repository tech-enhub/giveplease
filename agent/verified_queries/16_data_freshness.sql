-- Q: How up to date is the data?
SELECT MIN(receipt_date) AS first_receipt, MAX(receipt_date) AS latest_receipt, COUNT(*) AS counted_receipts
FROM `{{PROJECT_ID}}.gp_curated.v_donations`
