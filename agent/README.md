# GivePlease data agent (Track 1)

The Conversational Analytics data agent is kept as files here and created or updated
through the API with `manage_agent.py`. It is not managed by Terraform (decision 11 Dec 2026).
Terraform in `envs/poc` owns everything around it: the curated views it reads, the
authorised-dataset access from `gp_curated` to `gp_raw`, and the `gp-agent-app` service account.

| File | What it holds |
|---|---|
| `system_instruction.md` | Role, business rules, clarifying and decline rules, answer format |
| `tables.json` | The three curated views and their column descriptions |
| `verified_queries/*.sql` | Verified queries; line 1 is `-- Q: <question>`, `{{PROJECT_ID}}` is filled in |
| `manage_agent.py` | `check`, `create`, `update`, `show`, `ask` |

Location: `global` (decision 14 Dec 2026, agreed by GivePlease). A Tokyo (`asia-northeast1`) agent could not query the Singapore views: it ran its BigQuery jobs in Tokyo. The location can't be changed after creation; set `AGENT_LOCATION` to use another one. Personal data still never leaves Singapore: the agent reads only the `gp_curated` views, and the data is stored and queried in `asia-southeast1`.
Per-query cap: 1 GiB billed (`AGENT_MAX_BILLED_BYTES`).

## Use (Cloud Shell, project owner)

```bash
cd ~ && git clone https://github.com/tech-enhub/giveplease.git && cd giveplease/agent
gcloud config set project giveplease-ai-reports
python3 manage_agent.py check          # read-only
python3 manage_agent.py create         # once
python3 manage_agent.py ask "What was the total amount donated each year?"
python3 manage_agent.py update         # after changing any file here
AGENT_LOCATION=asia-northeast1 python3 manage_agent.py delete --confirm   # remove an agent at another location
```

After every data reload, update the "Data as of" date at the end of `system_instruction.md` and run `update`.
