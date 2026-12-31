# Curated layer for the data agent (Track 1). The views apply the business rules
# once and leave out personal columns, so the agent never reads gp_raw directly.

locals {
  curated_views = {
    v_donations = {
      description = "One row per counted donation receipt (status Completed or Open). Business rules applied; no personal columns. Use for every donation total, count and donor figure. Has the age band at the time of payment and a complete-year flag."
    }
    v_receipt_status = {
      description = "One row per receipt in any status, for questions about voids, refunds and open receipts. Not for donation totals."
    }
    v_ramadan_calendar = {
      description = "One row per Ramadan day (Day 1 to 30) with its date, for 2019 and 2022 to 2026, using GivePlease's 30-day Ramadan windows. Join calendar_date to receipt_date. Use for every Ramadan question; never guess Ramadan dates. 2020 and 2021 are not in the calendar yet."
    }
    v_payers = {
      description = "One row per payer: payer type, country, deleted flag and an age band based on today's age. No gender or birth dates. For age at the time of payment use v_donations.age_band_at_payment or v_payer_year."
    }
  }
}

resource "google_bigquery_table" "curated_view" {
  for_each = local.curated_views

  project     = var.project_id
  dataset_id  = module.bigquery.dataset_ids["gp_curated"]
  table_id    = each.key
  description = each.value.description

  view {
    query          = templatefile("${path.module}/sql/${each.key}.sql", { project_id = var.project_id })
    use_legacy_sql = false
  }

  # Views hold no data and are rebuilt from code, so they can be replaced freely.
  deletion_protection = false

  depends_on = [module.bigquery]
}

# v_payer_year is built on v_donations, so it is created after the other views.
resource "google_bigquery_table" "curated_view_payer_year" {
  project     = var.project_id
  dataset_id  = module.bigquery.dataset_ids["gp_curated"]
  table_id    = "v_payer_year"
  description = "One row per identified payer per year with a counted payment: amount, receipts, previous and next payment year, retention flags, age reached that year and age at the last payment. The payer is shown only as payer_key. For cohort, retention, attrition, return and single-age questions."

  view {
    query          = templatefile("${path.module}/sql/v_payer_year.sql", { project_id = var.project_id })
    use_legacy_sql = false
  }

  deletion_protection = false

  depends_on = [google_bigquery_table.curated_view]
}

# Authorise every view in gp_curated to read gp_raw. Readers of gp_curated then
# need no access to gp_raw, which keeps the personal columns out of their reach.
resource "google_bigquery_dataset_access" "curated_reads_raw" {
  project    = var.project_id
  dataset_id = module.bigquery.dataset_ids["gp_raw"]

  dataset {
    dataset {
      project_id = var.project_id
      dataset_id = module.bigquery.dataset_ids["gp_curated"]
    }
    target_types = ["VIEWS"]
  }
}
