# IGLG HPC Skills (Claude Code)

Follow [`AGENTS.md`](AGENTS.md) and load the matching skill under `skills/iglg-*/SKILL.md` (installed to `~/.claude/skills/iglg-*` via `bash install.sh` with full YAML frontmatter preserved).

Critical guardrails on `iglg` (`IGLG` Aliyun Beijing E-HPC):
- Never run heavy jobs on `login0`; never submit to default partition `comp` (0 nodes).
- Always set `-p luna|terra|sol|astra`, `--mem` (<= 60G/240G/480G/960G), and `--time`; validate first with `python3 scripts/iglg-sbatch-check.py <file>`.
- Use `oss-cn-beijing-internal.aliyuncs.com` for `<OSS_BUCKET>` and restore deep-cold objects on `login0` before launching compute nodes.
- After jobs finish, run `bash scripts/iglg-job-report.sh <job_id>` to verify `MaxRSS`, estimated cost, and `idle~` node release with minimal token usage.
