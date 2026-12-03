terraform {
  required_version = ">= 1.5.0, < 2.0.0"

  required_providers {
    google = {
      # 8.9.0+ is needed for google_gemini_data_analytics_data_agent with table schema
      # descriptions, example (verified) queries and model options (WBS 4.1.1).
      source  = "hashicorp/google"
      version = ">= 8.9.0, < 9.0.0"
    }
  }
}
