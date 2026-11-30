#!/usr/bin/env bash
# 按制表符分隔的样本清单批量生成并提交 .sbatch（需在登录节点运行）
# 用法: bash batch_from_list.sh samples.tsv [--dry-run]
# samples.tsv 格式: sample_id<TAB>input_path
set -euo pipefail

SAMPLES_FILE="${1:-}"
DRY_RUN="${2:-}"

if [[ -z "$SAMPLES_FILE" ]] || [[ ! -f "$SAMPLES_FILE" ]]; then
  echo "Usage: bash batch_from_list.sh <samples.tsv> [--dry-run]" >&2
  exit 1
fi

PARTITION="luna"
CPUS=8
MEM="30G"
WALLTIME="02:00:00"
mkdir -p logs generated_jobs

count=0
while IFS=$'\t' read -r SAMPLE INPUT; do
  [[ -z "$SAMPLE" || "$SAMPLE" == \#* ]] && continue
  JOB_SCRIPT="generated_jobs/${SAMPLE}.sbatch"
  cat > "$JOB_SCRIPT" <<EOF
#!/usr/bin/env bash
#SBATCH --job-name=${SAMPLE}
#SBATCH --partition=${PARTITION}
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=${CPUS}
#SBATCH --mem=${MEM}
#SBATCH --time=${WALLTIME}
#SBATCH --output=logs/${SAMPLE}-%j.out
#SBATCH --error=logs/${SAMPLE}-%j.err

set -euo pipefail
echo "[START] sample=${SAMPLE} host=\$(hostname) time=\$(date -Iseconds)"
# TODO: 替换为实际分析命令
echo "Input: ${INPUT}"
echo "[END]   sample=${SAMPLE} time=\$(date -Iseconds)"
EOF
  if [[ "$DRY_RUN" == "--dry-run" ]]; then
    echo "[dry-run] generated $JOB_SCRIPT"
  else
    sbatch "$JOB_SCRIPT"
    sleep 1
  fi
  count=$((count + 1))
done < "$SAMPLES_FILE"

echo "Processed ${count} sample(s)."
