#!/usr/bin/env bash
#SBATCH --job-name=iglg-jupyter
#SBATCH --partition=terra         # 单细胞/空间交互常用 terra(32c/240G)，轻量可改为 luna
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=04:00:00           # 务必设上限！用完请立刻 scancel 释放计费节点
#SBATCH --output=logs/jupyter-%j.out
#SBATCH --error=logs/jupyter-%j.err

set -euo pipefail

PORT=$((8888 + (SLURM_JOB_ID % 1000)))
NODE=$(hostname -s)

echo "NODE=${NODE}"
echo "PORT=${PORT}"
echo "SSH tunnel on local Mac:"
echo "  ssh -N -L ${PORT}:${NODE}:${PORT} iglg"

# --- 按实际环境启用 jupyter lab ---
# source /opt/miniforge3/etc/profile.d/conda.sh && conda activate scenv
exec jupyter lab --no-browser --ip=0.0.0.0 --port="${PORT}"
