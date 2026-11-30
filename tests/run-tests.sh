#!/usr/bin/env bash
# Automated test suite for iglg-hpc-skills
# Usage: bash tests/run-tests.sh [--live]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LIVE=0
[[ "${1:-}" == "--live" ]] && LIVE=1

PASS=0
FAIL=0
ok()   { echo "  [PASS] $1"; PASS=$((PASS + 1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL + 1)); }

echo "=== 1. Skill Structure & Frontmatter Validation ==="
SKILLS=(iglg-hpc iglg-slurm iglg-ops iglg-data iglg-env iglg-docs)
for s in "${SKILLS[@]}"; do
  f="${ROOT}/skills/${s}/SKILL.md"
  if [[ -f "$f" ]] && head -n 1 "$f" | grep -q '^---$' && grep -q "^name: ${s}$" "$f" && grep -q '^description:' "$f"; then
    ok "${s}/SKILL.md valid frontmatter"
  else
    fail "${s}/SKILL.md missing or invalid frontmatter"
  fi
  if [[ -f "${ROOT}/skills/${s}/agents/openai.yaml" ]]; then
    ok "${s}/agents/openai.yaml present"
  else
    fail "${s}/agents/openai.yaml missing"
  fi
done

echo ""
echo "=== 2. Script Syntax Checks ==="
while IFS= read -r shf; do
  if bash -n "$shf"; then
    ok "bash -n $(basename "$shf")"
  else
    fail "bash -n $(basename "$shf")"
  fi
done < <(find "$ROOT" -maxdepth 4 -type f -name '*.sh' | sort)

while IFS= read -r pyf; do
  if python3 -m py_compile "$pyf"; then
    ok "py_compile $(basename "$pyf")"
  else
    fail "py_compile $(basename "$pyf")"
  fi
done < <(find "$ROOT" -maxdepth 4 -type f -name '*.py' | sort)

echo ""
echo "=== 3. iglg-sbatch-check.py Unit Tests ==="
TMPDIR_T="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_T"' EXIT

# 3a. Valid templates must PASS
for tpl in basic.sbatch array.sbatch jupyter.sbatch; do
  if python3 "${ROOT}/scripts/iglg-sbatch-check.py" "${ROOT}/skills/iglg-slurm/templates/${tpl}" >/dev/null; then
    ok "template ${tpl} passes validator"
  else
    fail "template ${tpl} unexpectedly failed validator"
  fi
done

# 3b. Missing partition must FAIL
cat > "${TMPDIR_T}/bad_nopart.sbatch" <<'EOF'
#!/usr/bin/env bash
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=01:00:00
echo hi
EOF
if ! python3 "${ROOT}/scripts/iglg-sbatch-check.py" "${TMPDIR_T}/bad_nopart.sbatch" >/dev/null 2>&1; then
  ok "rejects missing --partition (comp 0-node trap)"
else
  fail "did NOT reject missing --partition"
fi

# 3c. Missing --mem must FAIL
cat > "${TMPDIR_T}/bad_nomem.sbatch" <<'EOF'
#!/usr/bin/env bash
#SBATCH --partition=luna
#SBATCH --cpus-per-task=4
#SBATCH --time=01:00:00
echo hi
EOF
if ! python3 "${ROOT}/scripts/iglg-sbatch-check.py" "${TMPDIR_T}/bad_nomem.sbatch" >/dev/null 2>&1; then
  ok "rejects missing --mem (DefMemPerCPU=512M trap)"
else
  fail "did NOT reject missing --mem"
fi

# 3d. Nominal 64G on luna (> 62888 MB real cap) must FAIL
cat > "${TMPDIR_T}/bad_overmem.sbatch" <<'EOF'
#!/usr/bin/env bash
#SBATCH --partition=luna
#SBATCH --cpus-per-task=16
#SBATCH --mem=64G
#SBATCH --time=01:00:00
echo hi
EOF
if ! python3 "${ROOT}/scripts/iglg-sbatch-check.py" "${TMPDIR_T}/bad_overmem.sbatch" >/dev/null 2>&1; then
  ok "rejects 64G on luna (exceeds 62888 MB real cap)"
else
  fail "did NOT reject 64G on luna"
fi

# 3e. Public OSS endpoint must WARN
cat > "${TMPDIR_T}/warn_oss.sbatch" <<'EOF'
#!/usr/bin/env bash
#SBATCH --partition=luna
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=00:30:00
ossutil cp oss://example-bucket/a ./ -e oss-cn-beijing.aliyuncs.com
EOF
if python3 "${ROOT}/scripts/iglg-sbatch-check.py" "${TMPDIR_T}/warn_oss.sbatch" | grep -q "public OSS endpoint"; then
  ok "warns on public OSS endpoint"
else
  fail "did NOT warn on public OSS endpoint"
fi

echo ""
echo "=== 4. Installer Dry-Run & Secret Redaction Check ==="
if bash "${ROOT}/install.sh" --dry-run >/dev/null; then
  ok "install.sh --dry-run succeeds"
else
  fail "install.sh --dry-run failed"
fi

# Verify no sensitive cluster IP / resource IDs / personal username leaked in repo files
LEAK_PAT='123\.56\.205\.188|ehpc-bj-grke|i-2ze6gvng|01225uihm|zhangshichao|lab-omics-bj|10\.67\.0\.0'
if grep -rnE "$LEAK_PAT" "$ROOT" --exclude-dir=dist --exclude-dir=.git --exclude=run-tests.sh >/dev/null 2>&1; then
  fail "sensitive cluster identifier found in repo files"
else
  ok "no sensitive IPs/IDs/usernames in repo files"
fi

if [[ "$LIVE" -eq 1 ]]; then
  echo ""
  echo "=== 5. Live Read-Only IGLG Checks (0 compute cost) ==="
  if bash "${ROOT}/scripts/iglg-doctor.sh" >/dev/null; then
    ok "iglg-doctor.sh live read-only check"
  else
    fail "iglg-doctor.sh live check failed"
  fi
  if bash "${ROOT}/scripts/iglg-status.sh" >/dev/null; then
    ok "iglg-status.sh live read-only check"
  else
    fail "iglg-status.sh live check failed"
  fi
  if bash "${ROOT}/scripts/iglg-job-report.sh" 1 >/dev/null; then
    ok "iglg-job-report.sh live read-only check (job 1)"
  else
    fail "iglg-job-report.sh live check failed"
  fi
fi

echo ""
echo "Summary: PASS=${PASS} FAIL=${FAIL}"
[[ "$FAIL" -eq 0 ]]
