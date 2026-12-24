# GivePlease data agent (Track 1)

The live data agent is **Giveplease-Donations** (`agent_295bb92a-78f9-4dd0-970c-7f4587cfd026`, location `global`).
It is built and edited in the BigQuery console (Agents), and changes go live with Save and then Publish.
It is not managed by Terraform (decision 11 Dec 2026).

**This folder is a read-only copy.** It records what the published agent contains: the instructions,
the knowledge sources and all 33 verified queries. Nothing here is applied automatically. After any change
in the console, copy the same change into these files and commit it, so the repo stays in step.

Terraform in `envs/poc` owns everything around the agent: the curated views it reads, the
authorised-dataset access from `gp_curated` to `gp_raw`, and the `gp-agent-app` service account.

| File | What it holds |
|---|---|
| `system_instruction.md` | Role, business rules, clarifying and decline rules, answer format |
| `tables.json` | Curated views and their column descriptions (the console agent uses v_donations, v_receipt_status, v_payers, v_payer_year) |
| `verified_queries/*.sql` | The 33 verified queries, as published; line 1 is `-- Q: <question>`, `{{PROJECT_ID}}` is filled in |
| `manage_agent.py` | Script used for the earlier API-built agent `giveplease-donations` (kept for reference; that agent is to be deleted) |

Location: `global` (decision 14 Dec 2026, agreed by GivePlease). A Tokyo (`asia-northeast1`) agent could not query the Singapore views: it ran its BigQuery jobs in Tokyo. The location can't be changed after creation; set `AGENT_LOCATION` to use another one. Personal data still never leaves Singapore: the agent reads only the `gp_curated` views, and the data is stored and queried in `asia-southeast1`.
Per-query cap: 1 GiB billed (`AGENT_MAX_BILLED_BYTES`).

## Script use (reference only, earlier agent)

```bash
cd ~ && git clone https://github.com/tech-enhub/giveplease.git && cd giveplease/agent
gcloud config set project giveplease-ai-reports
python3 manage_agent.py check          # read-only
python3 manage_agent.py create         # once
python3 manage_agent.py ask "What was the total amount donated each year?"
python3 manage_agent.py update         # after changing any file here
AGENT_LOCATION=asia-northeast1 python3 manage_agent.py delete --confirm   # remove an agent at another location
```

After every data reload, update the "Data as of" date in the agent's instructions in the console, publish, and copy the change into `system_instruction.md`.
