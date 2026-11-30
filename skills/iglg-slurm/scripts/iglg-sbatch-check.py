#!/usr/bin/env python3
"""Deterministic local pre-flight validator & cost estimator for IGLG Slurm scripts.

Catches IGLG-specific traps before sbatch:
- Missing partition or default 'comp' partition (0 nodes -> hangs forever)
- Missing --mem / --mem-per-cpu (DefMemPerCPU=512M -> instant OOM)
- Requesting more CPUs or RAM than real allocatable node capacity
- Missing --time (risk of runaway billed cloud ECS node)
- Public OSS endpoint instead of internal cn-beijing endpoint
"""
import argparse
import math
import os
import re
import sys

# Real allocatable limits verified on IGLG Beijing E-HPC (2026-11-30)
PARTITIONS = {
    "luna":  {"nodes": 2, "cpus": 16,  "mem_mb": 62888,   "list_rate": 4.0607,  "disc_rate": 2.03035, "sku": "g9i.4xlarge"},
    "terra": {"nodes": 2, "cpus": 32,  "mem_mb": 253352,  "list_rate": 10.6666, "disc_rate": 5.33330, "sku": "r9i.8xlarge"},
    "sol":   {"nodes": 1, "cpus": 64,  "mem_mb": 507304,  "list_rate": 21.2491, "disc_rate": 10.62455,"sku": "r9i.16xlarge"},
    "astra": {"nodes": 1, "cpus": 128, "mem_mb": 1015208, "list_rate": 42.4143, "disc_rate": 21.20715,"sku": "r9i.32xlarge"},
}


def parse_mem_mb(val: str) -> int:
    m = re.fullmatch(r"(\d+(?:\.\d+)?)([KMGTP]?)(?:i?B)?", val.strip(), re.I)
    if not m:
        raise ValueError(f"Unrecognized memory format: {val}")
    num = float(m.group(1))
    unit = (m.group(2) or "M").upper()
    scale = {"K": 1 / 1024, "M": 1, "G": 1024, "T": 1024 * 1024, "P": 1024**3}[unit]
    return int(math.ceil(num * scale))


def parse_time_hours(val: str) -> float:
    s = val.strip()
    days = 0
    if "-" in s:
        d_part, s = s.split("-", 1)
        days = int(d_part)
    parts = [int(x) for x in s.split(":")]
    if len(parts) == 1:
        mins = parts[0]
        return days * 24.0 + mins / 60.0
    if len(parts) == 2:
        # Slurm MM:SS if no days, HH:MM if days present
        if days > 0:
            return days * 24.0 + parts[0] + parts[1] / 60.0
        return parts[0] / 60.0 + parts[1] / 3600.0
    if len(parts) == 3:
        return days * 24.0 + parts[0] + parts[1] / 60.0 + parts[2] / 3600.0
    raise ValueError(f"Unrecognized time format: {val}")


def parse_array_count(val: str) -> int:
    # Rough task count from e.g. 1-10%2 or 1,3,5
    base = val.split("%", 1)[0]
    total = 0
    for chunk in base.split(","):
        chunk = chunk.strip()
        if not chunk:
            continue
        if "-" in chunk:
            rng, *step_part = chunk.split(":")
            a, b = [int(x) for x in rng.split("-", 1)]
            step = int(step_part[0]) if step_part else 1
            total += max(0, (b - a) // step + 1)
        else:
            total += 1
    return max(1, total)


def parse_sbatch(path: str):
    opts = {}
    body_lines = []
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            stripped = line.strip()
            if stripped.startswith("#SBATCH"):
                rest = stripped[len("#SBATCH"):].strip()
                # Strip inline comment
                rest = re.split(r"\s+#", rest, maxsplit=1)[0].strip()
                tokens = rest.split()
                i = 0
                while i < len(tokens):
                    tok = tokens[i]
                    if tok.startswith("--"):
                        if "=" in tok:
                            k, v = tok[2:].split("=", 1)
                            opts[k] = v
                        elif i + 1 < len(tokens) and not tokens[i + 1].startswith("-"):
                            opts[tok[2:]] = tokens[i + 1]
                            i += 1
                        else:
                            opts[tok[2:]] = "true"
                    elif tok.startswith("-") and len(tok) == 2:
                        short_map = {
                            "-p": "partition", "-N": "nodes", "-n": "ntasks",
                            "-c": "cpus-per-task", "-t": "time", "-J": "job-name",
                            "-o": "output", "-e": "error", "-a": "array",
                        }
                        key = short_map.get(tok, tok[1:])
                        if i + 1 < len(tokens):
                            opts[key] = tokens[i + 1]
                            i += 1
                    i += 1
            else:
                body_lines.append(line)
    return opts, "".join(body_lines)


def main():
    ap = argparse.ArgumentParser(description="Pre-flight validator for IGLG Slurm .sbatch scripts")
    ap.add_argument("script", help="Path to .sbatch script")
    args = ap.parse_args()

    if not os.path.isfile(args.script):
        print(f"ERROR: file not found: {args.script}", file=sys.stderr)
        sys.exit(2)

    opts, body = parse_sbatch(args.script)
    errors = []
    warnings = []

    part = opts.get("partition", "")
    if not part:
        errors.append("Missing --partition/-p. Default partition 'comp' has 0 nodes and will never run.")
    elif part == "comp":
        errors.append("Partition 'comp' has 0 nodes on IGLG. Choose one of: luna, terra, sol, astra.")
    elif part not in PARTITIONS:
        errors.append(f"Unknown partition '{part}'. Valid IGLG partitions: {', '.join(PARTITIONS)}.")

    nodes = int(opts.get("nodes", "1").split("-")[0])
    ntasks = int(opts.get("ntasks", "1"))
    cpus_per_task = int(opts.get("cpus-per-task", "1"))
    total_cpus = ntasks * cpus_per_task

    mem_spec = opts.get("mem")
    mem_per_cpu = opts.get("mem-per-cpu")
    mem_mb = None
    if not mem_spec and not mem_per_cpu:
        errors.append("Missing --mem or --mem-per-cpu. IGLG DefMemPerCPU=512M will cause OOM for most jobs.")
    else:
        try:
            if mem_spec:
                mem_mb = parse_mem_mb(mem_spec)
            elif mem_per_cpu:
                mem_mb = parse_mem_mb(mem_per_cpu) * total_cpus
        except ValueError as exc:
            errors.append(str(exc))

    if part in PARTITIONS:
        spec = PARTITIONS[part]
        if nodes > spec["nodes"]:
            errors.append(f"Requested {nodes} nodes exceeds '{part}' max ({spec['nodes']}).")
        if total_cpus > spec["cpus"] * nodes:
            errors.append(f"Requested {total_cpus} CPUs exceeds '{part}' capacity ({spec['cpus']} CPU/node).")
        if mem_mb is not None and mem_mb > spec["mem_mb"]:
            safe_g = (spec["mem_mb"] // 1024) - 1
            errors.append(
                f"Requested {mem_mb} MB exceeds '{part}' real allocatable RAM ({spec['mem_mb']} MB). "
                f"Use <= {safe_g}G (never request raw nominal 64G/256G/512G/1024G)."
            )
        # Hint if oversized partition for tiny request
        if part in ("terra", "sol", "astra") and total_cpus <= 16 and (mem_mb or 0) <= 60 * 1024:
            warnings.append(f"Small resource request on '{part}' ({spec['sku']}); consider 'luna' to save cost.")

    time_str = opts.get("time")
    hours = None
    if not time_str:
        warnings.append("No --time set. Always set a realistic walltime cap on pay-as-you-go cloud nodes.")
    else:
        try:
            hours = parse_time_hours(time_str)
            if hours > 48:
                warnings.append(f"Long walltime ({time_str} = {hours:.1f}h) on billed pay-as-you-go node; verify checkpointing.")
        except ValueError as exc:
            errors.append(str(exc))

    if "oss-cn-beijing.aliyuncs.com" in body and "internal" not in body:
        warnings.append("Found public OSS endpoint 'oss-cn-beijing.aliyuncs.com'; use 'oss-cn-beijing-internal.aliyuncs.com' to avoid traffic fees.")

    if not opts.get("output"):
        warnings.append("No --output/-o log path set (defaults to slurm-%j.out in submit directory).")

    # Summary
    array_tasks = parse_array_count(opts["array"]) if "array" in opts else 1
    print(f"Script:    {args.script}")
    print(f"Partition: {part or '(MISSING)'} | Nodes: {nodes} | CPUs: {total_cpus} | Mem: {mem_mb or '(MISSING)'} MB | Time: {time_str or '(none)'} | ArrayTasks: {array_tasks}")

    if part in PARTITIONS and hours is not None:
        spec = PARTITIONS[part]
        # Worst-case ceiling if each task runs full walltime on dedicated node(s)
        est_hours = hours * nodes * array_tasks
        disc_max = est_hours * spec["disc_rate"]
        list_max = est_hours * spec["list_rate"]
        print(
            f"Cost cap:  <= ¥{disc_max:.2f} (50% teacher disc @ ¥{spec['disc_rate']:.2f}/node-h) "
            f"| <= ¥{list_max:.2f} (list @ ¥{spec['list_rate']:.2f}/node-h) [for {est_hours:.2f} max node-h]"
        )

    for w in warnings:
        print(f"WARN:  {w}")
    for e in errors:
        print(f"ERROR: {e}")

    if errors:
        print("RESULT: FAIL (fix errors before sbatch)")
        sys.exit(1)
    print("RESULT: PASS")


if __name__ == "__main__":
    main()
