# Temporary: brings the eight August 2026 gp_raw tables (created by bq load, outside Terraform)
# into state, so that the follow-up PR can delete them with Terraform instead of by hand.
# Delete this file, envs/poc/schemas/legacy/ and the legacy block in locals.tf in that PR.

import {
  for_each = toset(local.legacy_raw_tables)
  to       = module.bigquery.google_bigquery_table.this["legacy_${each.value}"]
  id       = "projects/${var.project_id}/datasets/gp_raw/tables/${each.value}"
}
