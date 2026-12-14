-- One row per receipt in any status, for questions about voids, refunds and open receipts.
-- Not for donation totals: use v_donations. No personal or load-trace columns.
SELECT
  receipt_no,
  receipt_date,
  EXTRACT(YEAR FROM receipt_date) AS year,
  FORMAT_DATE('%Y-%m', receipt_date) AS month,
  status,
  status IN ('Completed', 'Open') AS is_counted,
  amount,
  mosque_name,
  IFNULL(source_type, 'Unknown') AS channel,
  payment_mode_name
FROM `${project_id}.gp_raw.receipts`
