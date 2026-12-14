# Curated layer for the data agent (Track 1). The views apply the business rules
# once and leave out personal columns, so the agent never reads gp_raw directly.

locals {
  curated_views = {
    v_donations = {
      description = "One row per counted donation receipt (status Completed or Open). Business rules applied; no personal columns. Use for every donation total, count and donor figure."
    }
    v_receipt_status = {
      description = "One row per receipt in any status, for questions about voids, refunds and open receipts. Not for donation totals."
    }
    v_payers = {
      description = "One row per payer: payer type, country, deleted flag and an age band. No gender or birth dates."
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
