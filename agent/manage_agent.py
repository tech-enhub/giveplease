#!/usr/bin/env python3
"""Create, update and test the GivePlease data agent through the Conversational
Analytics API. Run it from Cloud Shell, signed in as a project owner.

The agent is defined by the files next to this script:
  system_instruction.md   instructions and business rules
  tables.json             the curated views and their column descriptions
  verified_queries/*.sql  verified queries (line 1: "-- Q: <question>")

Commands:
  python3 manage_agent.py check               read-only: endpoint answers, list existing agents
  python3 manage_agent.py create              create the agent (staged and published)
  python3 manage_agent.py update              push the current files to the agent
  python3 manage_agent.py show                print the agent as stored
  python3 manage_agent.py delete --confirm    delete the agent at AGENT_LOCATION (cannot be undone)
  python3 manage_agent.py ask "question"      ask one question, print answer, SQL and time
  python3 manage_agent.py ask --file q.txt --out results.csv   ask one question per line

Nothing here touches gp_raw: the agent only references gp_curated views.
"""
import argparse
import csv
import glob
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

PROJECT_ID = os.environ.get("PROJECT_ID", "giveplease-ai-reports")
LOCATION = os.environ.get("AGENT_LOCATION", "global")
AGENT_ID = os.environ.get("AGENT_ID", "giveplease-donations")
MAX_BILLED_BYTES = os.environ.get("AGENT_MAX_BILLED_BYTES", str(1024 ** 3))  # 1 GiB per query
HERE = os.path.dirname(os.path.abspath(__file__))


def base_url(location):
    # Same rule as Google's HTTP sample: global, single region, or multi-region.
    override = os.environ.get("CA_BASE_URL")
    if override:
        return override.rstrip("/")
    if not location or location == "global":
        return "https://geminidataanalytics.googleapis.com"
    if "-" in location:
        return f"https://geminidataanalytics-{location}.googleapis.com"
    return f"https://geminidataanalytics.{location}.rep.googleapis.com"


BASE = base_url(LOCATION)
PARENT = f"projects/{PROJECT_ID}/locations/{LOCATION}"
AGENT_NAME = f"{PARENT}/dataAgents/{AGENT_ID}"


def token(impersonate=None):
    cmd = ["gcloud", "auth", "print-access-token"]
    if impersonate:
        cmd.append(f"--impersonate-service-account={impersonate}")
    return subprocess.check_output(cmd, text=True).strip()


def call(method, path, body=None, impersonate=None):
    url = f"{BASE}/v1/{path}"
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {token(impersonate)}")
    req.add_header("Content-Type", "application/json")
    req.add_header("x-goog-user-project", PROJECT_ID)
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            raw = resp.read().decode()
    except urllib.error.HTTPError as e:
        sys.exit(f"HTTP {e.code} on {method} {url}\n{e.read().decode()}")
    return json.loads(raw) if raw.strip() else {}


def context():
    with open(os.path.join(HERE, "system_instruction.md"), encoding="utf-8") as f:
        instruction = f.read()
    with open(os.path.join(HERE, "tables.json"), encoding="utf-8") as f:
        tables = json.load(f)
    for t in tables:
        t["projectId"] = PROJECT_ID
    examples = []
    for path in sorted(glob.glob(os.path.join(HERE, "verified_queries", "*.sql"))):
        with open(path, encoding="utf-8") as f:
            lines = f.read().splitlines()
        if not lines or not lines[0].startswith("-- Q:"):
            sys.exit(f"{path}: line 1 must be '-- Q: <question>'")
        examples.append({
            "naturalLanguageQuestion": lines[0][len("-- Q:"):].strip(),
            "sqlQuery": "\n".join(lines[1:]).replace("{{PROJECT_ID}}", PROJECT_ID).strip(),
        })
    return {
        "systemInstruction": instruction,
        "datasourceReferences": {"bq": {"tableReferences": tables}},
        "options": {
            "analysis": {"python": {"enabled": False}},
            "datasource": {"bigQueryMaxBilledBytes": MAX_BILLED_BYTES},
        },
        "exampleQueries": examples,
    }


def agent_body():
    ctx = context()
    return {
        "description": "Answers GivePlease staff questions on donations from the curated views.",
        "dataAnalyticsAgent": {"stagingContext": ctx, "publishedContext": ctx},
    }


def wait(op):
    name = op.get("name", "")
    if not name.startswith("projects/") or "/operations/" not in name:
        return op
    for _ in range(60):
        op = call("GET", name)
        if op.get("done"):
            if "error" in op:
                sys.exit(json.dumps(op["error"], indent=2))
            return op.get("response", op)
        time.sleep(5)
    sys.exit(f"Still running after 5 minutes: {name}")


def walk(obj, key):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k == key:
                yield v
            yield from walk(v, key)
    elif isinstance(obj, list):
        for v in obj:
            yield from walk(v, key)


def ask(question, impersonate=None):
    body = {
        "parent": PARENT,
        "messages": [{"userMessage": {"text": question}}],
        "dataAgentContext": {"dataAgent": AGENT_NAME},
    }
    start = time.time()
    reply = call("POST", f"{PARENT}:chat", body, impersonate)
    seconds = round(time.time() - start, 1)
    texts, sqls = [], []
    for text in walk(reply, "text"):
        parts = text.get("parts", []) if isinstance(text, dict) else [text]
        texts += [p for p in parts if isinstance(p, str)]
    sqls = [s for s in walk(reply, "generatedSql") if isinstance(s, str)]
    return {"question": question, "seconds": seconds,
            "answer": "\n".join(texts).strip(), "sql": "\n---\n".join(sqls).strip()}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("check")
    sub.add_parser("create")
    sub.add_parser("update")
    sub.add_parser("show")
    d = sub.add_parser("delete")
    d.add_argument("--confirm", action="store_true", help="required: deleting cannot be undone")
    a = sub.add_parser("ask")
    a.add_argument("question", nargs="?")
    a.add_argument("--file", help="text file, one question per line")
    a.add_argument("--out", help="CSV file for the results")
    a.add_argument("--impersonate", help="service account to ask as, e.g. the web app's")
    args = p.parse_args()

    print(f"Endpoint {BASE}  agent {AGENT_NAME}", file=sys.stderr)
    if args.cmd == "check":
        # Read-only: proves the endpoint answers for this location and lists any agents.
        print(json.dumps(call("GET", f"projects/{PROJECT_ID}/locations/{LOCATION}"), indent=2))
        print(json.dumps(call("GET", f"{PARENT}/dataAgents"), indent=2))
    elif args.cmd == "create":
        print(json.dumps(wait(call("POST", f"{PARENT}/dataAgents?dataAgentId={AGENT_ID}", agent_body())), indent=2)[:3000])
    elif args.cmd == "update":
        mask = "description,dataAnalyticsAgent.stagingContext,dataAnalyticsAgent.publishedContext"
        print(json.dumps(wait(call("PATCH", f"{AGENT_NAME}?updateMask={mask}", agent_body())), indent=2)[:3000])
    elif args.cmd == "delete":
        if not args.confirm:
            sys.exit(f"This deletes {AGENT_NAME}. Run again with --confirm to go ahead.")
        print(json.dumps(wait(call("DELETE", AGENT_NAME)), indent=2))
        print(f"Deleted {AGENT_NAME}")
    elif args.cmd == "show":
        print(json.dumps(call("GET", AGENT_NAME), indent=2))
    elif args.cmd == "ask":
        questions = [args.question] if args.question else []
        if args.file:
            with open(args.file, encoding="utf-8") as f:
                questions += [q.strip() for q in f if q.strip()]
        if not questions:
            sys.exit("Give a question or --file")
        rows = []
        for q in questions:
            r = ask(q, args.impersonate)
            rows.append(r)
            print(f"\nQ: {q}\n({r['seconds']} s)\n{r['answer']}\n\nSQL:\n{r['sql']}\n" + "-" * 60)
        if args.out:
            with open(args.out, "w", newline="", encoding="utf-8") as f:
                w = csv.DictWriter(f, fieldnames=["question", "seconds", "answer", "sql"])
                w.writeheader()
                w.writerows(rows)
            print(f"Saved {len(rows)} results to {args.out}", file=sys.stderr)


if __name__ == "__main__":
    main()
