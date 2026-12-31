-- Ramadan calendar: one row per Ramadan day, so "Ramadan YYYY", "Day N" and "last 10 days"
-- always mean the same dates. Windows follow GivePlease's dashboard: a fixed 30-day window
-- from Day 1 (taken from their QA test cases, 29 Dec 2026). In the 29-day years the window
-- ends on Hari Raya, flagged in is_hari_raya. 2020 and 2021 are left out until GivePlease
-- confirms their Day 1. Dates only: the dashboard may use exact start and end times.
WITH windows AS (
  SELECT * FROM UNNEST([
    STRUCT(2019 AS ramadan_year, DATE '2019-05-06' AS day_1, CAST(NULL AS DATE) AS hari_raya_in_window),
    STRUCT(2022, DATE '2022-04-03', CAST(NULL AS DATE)),
    STRUCT(2023, DATE '2023-03-23', CAST(NULL AS DATE)),
    STRUCT(2024, DATE '2024-03-12', DATE '2024-04-10'),
    STRUCT(2025, DATE '2025-03-02', DATE '2025-03-31'),
    STRUCT(2026, DATE '2026-02-19', CAST(NULL AS DATE))
  ])
)
SELECT
  ramadan_year,
  day_number,
  DATE_ADD(day_1, INTERVAL day_number - 1 DAY) AS calendar_date,
  day_1 AS ramadan_start,
  DATE_ADD(day_1, INTERVAL 29 DAY) AS ramadan_end,
  day_number >= 21 AS is_last_10_days,
  IFNULL(DATE_ADD(day_1, INTERVAL day_number - 1 DAY) = hari_raya_in_window, FALSE) AS is_hari_raya
FROM windows
CROSS JOIN UNNEST(GENERATE_ARRAY(1, 30)) AS day_number
