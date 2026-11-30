#!/usr/bin/env bash
#SBATCH --job-name=iglg-array
#SBATCH --partition=luna
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=30G
#SBATCH --time=02:00:00
#SBATCH --array=1-4%2             # %2 控制最大并发，与 luna 2 节点上限匹配，省冷启动
#SBATCH --output=logs/%x-%A_%a.out
#SBATCH --error=logs/%x-%A_%a.err

set -euo pipefail

# samples.tsv 格式: sample_id<TAB>input_path（无表头，或用 NR==SLURM_ARRAY_TASK_ID+1 跳表头）
SAMPLE_SHEET="${SAMPLE_SHEET:-samples.tsv}"
LINE=$(sed -n "${SLURM_ARRAY_TASK_ID}p" "$SAMPLE_SHEET")
if [[ -z "$LINE" ]]; then
  echo "ERROR: Empty line for task ${SLURM_ARRAY_TASK_ID} in ${SAMPLE_SHEET}" >&2
  exit 1
fi

IFS=$'\t' read -r SAMPLE INPUT <<< "$LINE"
echo "[START] array=${SLURM_ARRAY_JOB_ID}_${SLURM_ARRAY_TASK_ID} sample=${SAMPLE} host=$(hostname) time=$(date -Iseconds)"

# --- 在此编写单样本命令 ---
echo "Processing sample=${SAMPLE} input=${INPUT}"

echo "[END]   sample=${SAMPLE} time=$(date -Iseconds)"
