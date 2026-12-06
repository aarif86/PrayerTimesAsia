#!/usr/bin/env python3
"""Cost guard: no paid GitHub Mac on automatic runs.

GitHub's own Macs (macos-*) cost about 10 times Linux. On 5 Dec 2026 checks on
macos-26 that ran on every push used up the whole Actions budget in a day and
blocked every repo. So any workflow that starts by itself (push, pull_request,
schedule, ...) must not land on a GitHub Mac.

Allowed:
  - macos-* only in workflows started by hand (workflow_dispatch / workflow_call),
  - or in a job gated with  if: github.event_name == 'workflow_dispatch',
  - or in a runs-on expression that picks the Mac from a hand-run input
    (contains "inputs.").
Fails with a plain message otherwise.
"""
import pathlib, sys
try:
    import yaml
except ImportError:
    sys.exit("PyYAML missing: pip install pyyaml")

MANUAL = {"workflow_dispatch", "workflow_call"}
bad = []
for path in sorted(pathlib.Path(".github/workflows").glob("*.y*ml")):
    doc = yaml.safe_load(path.read_text()) or {}
    on = doc.get("on", doc.get(True, {}))  # YAML 1.1 reads the key "on" as True
    if isinstance(on, str):
        triggers = {on}
    elif isinstance(on, list):
        triggers = set(on)
    else:
        triggers = set((on or {}).keys())
    automatic = triggers - MANUAL
    if not automatic:
        continue
    for name, job in (doc.get("jobs") or {}).items():
        runs_on = job.get("runs-on", "") if isinstance(job, dict) else ""
        text = " ".join(runs_on) if isinstance(runs_on, list) else str(runs_on)
        if "macos" not in text.lower():
            continue
        cond = str(job.get("if", "")).replace('"', "'")
        if "github.event_name == 'workflow_dispatch'" in cond and "||" not in cond:
            continue  # hand-run only job
        if "${{" in text and "inputs." in text:
            continue  # GitHub Mac only when picked by hand
        bad.append(f"{path}: job '{name}' runs on '{text}' and starts on {sorted(automatic)}")

if bad:
    print("Paid GitHub Mac on an automatic run. Use the rented Mac, or make it hand-run only:")
    print("\n".join("  " + b for b in bad))
    sys.exit(1)
print("Cost guard OK: no automatic run uses a paid GitHub Mac.")
