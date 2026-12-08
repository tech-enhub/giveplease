locals {
  landing_bucket_name = coalesce(var.landing_bucket_name, "${var.project_id}-landing")

  common_labels = merge(
    {
      project     = "giveplease-poc"
      environment = var.environment
      component   = "data-landing-zone"
      managed_by  = "terraform"
    },
    var.labels,
  )

  # APIs the landing zone needs. The budget API is added only when a budget is created.
  required_apis = toset(concat(
    [
      "bigquery.googleapis.com",
      "bigquerystorage.googleapis.com",
      "storage.googleapis.com",
      "iam.googleapis.com",
      "compute.googleapis.com",
      # Gemini / AI layer (WBS 1.4.1): Conversational Analytics data agent (Track 1),
      # Gemini for Google Cloud, and Vertex AI (Track 2 model access and quota checks).
      "geminidataanalytics.googleapis.com",
      "cloudaicompanion.googleapis.com",
      "aiplatform.googleapis.com",
    ],
    var.enable_budget ? ["billingbudgets.googleapis.com"] : [],
  ))

  datasets = {
    gp_raw = {
      friendly_name = "GivePlease raw"
      description   = "GivePlease receipt and payer exports as loaded: agreed types, cleaned text, no business rules. Contains personal data (names, gender, birth dates)."
    }
    gp_audit = {
      friendly_name = "GivePlease audit"
      description   = "Load log and, later, KPI reference values."
    }
    gp_curated = {
      friendly_name = "GivePlease curated"
      description   = "Cleaned tables and KPI views. Created empty for later steps."
    }
  }

  # Schemas for gp_raw live with the load kit (data/schemas/gp_raw), so the table definition
  # and the bq load use the same file. Loads replace the rows; Terraform owns the table.
  raw_schema_dir = "${path.module}/../../data/schemas/gp_raw"

  tables = merge(
    {
      load_log = {
        dataset_id          = "gp_audit"
        table_id            = "load_log"
        description         = "One row per table per load: row counts and load time."
        schema              = file("${path.module}/schemas/load_log.json")
        partition_field     = "loaded_at"
        deletion_protection = true
      }

      receipts = {
        dataset_id          = "gp_raw"
        table_id            = "receipts"
        description         = "One row per receipt, 2018 onwards, from the GivePlease 'All receipts YYYY' exports. on_behalf_of holds names (personal data). All statuses kept; totals normally use status = 'Completed'."
        schema              = file("${local.raw_schema_dir}/receipts.json")
        partition_field     = "receipt_date"
        partition_type      = "MONTH"
        clustering          = ["mosque_name", "status", "donation_type"]
        deletion_protection = true
      }

      payers = {
        dataset_id          = "gp_raw"
        table_id            = "payers"
        description         = "One row per payer from the GivePlease 'All payers' export. gender and birth_date are personal data."
        schema              = file("${local.raw_schema_dir}/payers.json")
        clustering          = ["payer_code"]
        deletion_protection = true
      }
    },
    # August 2026 donor tables, created by bq load outside Terraform. Imported (see imports.tf)
    # only so the next PR can delete them through Terraform. Remove this block in that PR.
    {
      for t in local.legacy_raw_tables : "legacy_${t}" => {
        dataset_id          = "gp_raw"
        table_id            = t
        description         = null
        schema              = file("${path.module}/schemas/legacy/${t}.json")
        deletion_protection = false
      }
    },
  )

  legacy_raw_tables = [
    "anonymous_donors",
    "normal_donors",
    "normal_donors_filtered",
    "normal_donors_ndwa",
    "normal_donors_ndwn",
    "onbehalf_deceased",
    "onbehalf_without_address",
    "onbehalf_without_nric",
  ]
}
