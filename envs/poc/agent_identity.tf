# Identity the web app uses to call the Conversational Analytics data agent.
# The API runs BigQuery queries with the caller's credentials, so this account
# can read gp_curated only: no access to gp_raw, gp_audit or the landing bucket.

module "agent_app" {
  source = "../../modules/service-account"

  project_id   = var.project_id
  account_id   = var.agent_app_service_account_id
  display_name = "GivePlease data agent caller"
  description  = "Used by the web app to chat with the data agent. Reads curated views only."

  # Run the agent's queries, chat with data agents, and use Gemini for Google Cloud
  # (both chat roles are required by the Conversational Analytics API).
  project_roles = [
    "roles/bigquery.jobUser",
    "roles/geminidataanalytics.dataAgentUser",
    "roles/cloudaicompanion.user",
  ]

  dataset_roles = {
    curated_data_viewer = {
      dataset_id = module.bigquery.dataset_ids["gp_curated"]
      role       = "roles/bigquery.dataViewer"
    }
  }

  depends_on = [google_project_service.required]
}
