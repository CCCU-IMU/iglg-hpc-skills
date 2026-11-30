#!/usr/bin/env bash
# Ultra-lightweight post-job report: 1 read-only SSH call on login0 + local CNY estimate.
# Zero compute nodes started; minimal output for low token usage.
set -euo pipefail

[[ -f "$HOME/.config/iglg-hpc/config.env" ]] && source "$HOME/.config/iglg-hpc/config.env"
HOST_ALIAS="${IGLG_SSH_ALIAS:-iglg}"
PRICE_MULT="${IGLG_PRICE_MULTIPLIER:-0.5}"
TAIL_LINES=20

usage() {
  cat <<'EOF'
Usage: iglg-job-report.sh <job_id> [--host <alias>] [--tail <N>]
  Queries sacct + sinfo on login0 in 1 SSH call, estimates CNY cost locally,
  verifies whether compute nodes returned to idle~ (powered off), and tails logs if failed.
EOF
}

if [[ $# -lt 1 ]] || [[ "$1" == "-h" ]] || [[ "$1" == "--help" ]]; then
  usage; exit 0
fi

JOB_ID="$1"; shift
while [[ $# -gt 0 ]]; do
  case "$1" in
    --host) HOST_ALIAS="$2"; shift 2 ;;
    --tail) TAIL_LINES="$2"; shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 1 ;;
  esac
done

RAW=$(ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST_ALIAS" "
echo '---SACCT---'
sacct -j '${JOB_ID}' --parsable2 --noheader \
  --format=JobID,JobName,Partition,AllocNodes,AllocCPUS,State,ExitCode,ElapsedRaw,Elapsed,MaxRSS,WorkDir 2>/dev/null || true
echo '---SINFO---'
sinfo -a -h -o '%P|%t|%D|%N' | grep -v '^comp' || true
echo '---STDPATHS---'
scontrol show job '${JOB_ID}' 2>/dev/null | grep -E 'StdOut=|StdErr=' | tr ' ' '\n' | grep -E '^Std(Out|Err)=' || true
")

python3 - "$JOB_ID" "$PRICE_MULT" "$RAW" "$HOST_ALIAS" "$TAIL_LINES" <<'PY'
import subprocess, sys

job_id, mult_s, raw, host_alias, tail_n = sys.argv[1:]
mult = float(mult_s)

# Beijing 9th-gen hourly list prices (CNY / node-hour)
LIST_RATES = {
    "luna": 4.0607,
    "terra": 10.6666,
    "sol": 21.2491,
    "astra": 42.4143,
}

sections = {"SACCT": [], "SINFO": [], "STDPATHS": []}
cur = None
for line in raw.splitlines():
    if line == "---SACCT---": cur = "SACCT"; continue
    if line == "---SINFO---": cur = "SINFO"; continue
    if line == "---STDPATHS---": cur = "STDPATHS"; continue
    if cur and line.strip():
        sections[cur].append(line.strip())

if not sections["SACCT"]:
    print(f"Job {job_id}: no sacct records found yet (check squeue or job ID).")
    sys.exit(1)

main_row = None
max_rss = ""
for r in sections["SACCT"]:
    cols = r.split("|")
    if len(cols) < 11:
        continue
    jid = cols[0]
    if jid == job_id or (main_row is None and "." not in jid):
        main_row = cols
    if cols[9] and (not max_rss or cols[9] != "0"):
        max_rss = cols[9]

if main_row is None:
    main_row = sections["SACCT"][0].split("|")

jid, jname, part, nodes_s, cpus_s, state, exit_code, elapsed_raw_s, elapsed, rss_main, workdir = main_row[:11]
rss = max_rss or rss_main or "n/a"
nodes = max(1, int(nodes_s)) if nodes_s.isdigit() else 1
elapsed_sec = int(elapsed_raw_s) if elapsed_raw_s.isdigit() else 0

rate_list = LIST_RATES.get(part)
if rate_list and elapsed_sec > 0:
    # Include conservative +120s PowerSaving SuspendTime buffer in upper bound note
    node_h = (elapsed_sec / 3600.0) * nodes
    node_h_with_idle = ((elapsed_sec + 120) / 3600.0) * nodes
    c_disc = node_h * rate_list * mult
    c_disc_hi = node_h_with_idle * rate_list * mult
    c_list = node_h * rate_list
    cost_line = f"EstCost: ¥{c_disc:.3f}–¥{c_disc_hi:.3f} (x{mult:g}, incl. 2m idle) | List: ¥{c_list:.3f}"
elif elapsed_sec == 0:
    cost_line = "EstCost: ¥0.000 (0s compute)"
else:
    cost_line = f"EstCost: unknown partition '{part}'"

# Check node release status for that partition
part_states = [line for line in sections["SINFO"] if line.startswith(part + "|")]
billed_states = [s for s in part_states if not s.split("|")[1].endswith("~")]
release_status = "ALL idle~ (released, ¥0)" if not billed_states else "STILL ACTIVE: " + ", ".join(billed_states)

print(f"Job {jid} ({jname}) | Part: {part} | State: {state} ({exit_code})")
print(f"Runtime: {elapsed} ({elapsed_sec}s) | Nodes: {nodes} | CPUs: {cpus_s} | MaxRSS: {rss}")
print(cost_line)
print(f"Nodes({part}): {release_status}")

# Only fetch small tail of stderr if job did not complete cleanly
if not state.startswith("COMPLETED") and int(tail_n) > 0:
    err_path = ""
    for line in sections["STDPATHS"]:
        if line.startswith("StdErr="):
            err_path = line.split("=", 1)[1]
    if err_path:
        print(f"--- tail -{tail_n} {err_path} ---")
        subprocess.run(
            ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", host_alias,
             f"test -f '{err_path}' && tail -n {tail_n} '{err_path}' || echo '(log file not found)'"],
            check=False,
        )
PY
