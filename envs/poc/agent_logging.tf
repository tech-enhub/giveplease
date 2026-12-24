# Conversation logging for the data agent (Giveplease-Donations).
# When logging is on, the Conversational Analytics service agent streams each conversation
# turn (prompt, answer, user ID, session ID, timings) into gp_audit.agent_conversation_log.
# It needs bigquery.tables.create and bigquery.tables.updateData on gp_audit.
# gp_audit is Singapore-only and admin-only: testers and the web app have no access to it.
# Logging itself is switched on in the agent's settings (console), after this is applied.

resource "google_bigquery_dataset_iam_member" "agent_logging_writer" {
  project    = var.project_id
  dataset_id = module.bigquery.dataset_ids["gp_audit"]
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-geminidataanalytics.iam.gserviceaccount.com"
}
