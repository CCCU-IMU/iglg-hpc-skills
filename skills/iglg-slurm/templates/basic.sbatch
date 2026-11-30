#!/usr/bin/env bash
#SBATCH --job-name=iglg-job
#SBATCH --partition=luna          # 必选: luna(16c/60G) | terra(32c/240G) | sol(64c/480G) | astra(128c/960G)
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G                 # 必选: 禁止省略(默认仅512M/CPU), 且不可超分区真实上限
#SBATCH --time=02:00:00           # 必选: 防止云端按量节点失控计费
#SBATCH --output=logs/%x-%j.out
#SBATCH --error=logs/%x-%j.err

set -euo pipefail

echo "[START] job=${SLURM_JOB_ID} host=$(hostname) cpus=${SLURM_CPUS_PER_TASK} time=$(date -Iseconds)"

# --- 激活环境（按需修改） ---
# source /opt/miniforge3/etc/profile.d/conda.sh && conda activate <env>

# --- 你的分析命令 ---
echo "Replace with analysis command"

echo "[END]   job=${SLURM_JOB_ID} time=$(date -Iseconds)"
