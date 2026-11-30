#!/usr/bin/env bash
# Fast 1-SSH-call metadata snapshot for iglg-docs (cluster or project mode)
set -euo pipefail

[[ -f "$HOME/.config/iglg-hpc/config.env" ]] && source "$HOME/.config/iglg-hpc/config.env"
HOST_ALIAS="${IGLG_SSH_ALIAS:-iglg}"
MODE="${1:-cluster}"
TARGET_PATH="${2:-}"

if [[ "$MODE" == "cluster" ]]; then
  ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST_ALIAS" '
  echo "# Cluster Snapshot ($(date -Iseconds))"
  echo "## Host"
  hostname; . /etc/os-release && echo "$PRETTY_NAME"; nproc; free -h | head -n 2
  echo "## Mounts & Disk"
  df -h / /home /opt
  echo "## Slurm Partitions"
  sinfo -a -o "%P %a %D %t %c %m %N"
  echo "## Slurm Key Config"
  scontrol show config | grep -E "DefMemPerCPU|SuspendTime|ResumeTimeout|AccountingStorageType|SelectType" || true
  echo "## /opt Overview"
  ls -la /opt /opt/ehpcmodulefiles /opt/ehpc_softwares 2>/dev/null || true
  echo "## Home Top-Level (depth 2)"
  find "$HOME" -maxdepth 2 -not -path "*/.*" 2>/dev/null | sort | head -n 120
  echo "## Conda / Micromamba / Pixi / R"
  for c in conda mamba micromamba pixi Rscript nextflow snakemake apptainer ossutil; do
    command -v "$c" 2>/dev/null || true
  done
  command -v conda >/dev/null 2>&1 && conda env list || true
  command -v micromamba >/dev/null 2>&1 && micromamba env list || true
  '
elif [[ "$MODE" == "project" ]]; then
  if [[ -z "$TARGET_PATH" ]]; then
    echo "Usage: iglg-snapshot.sh project <remote_project_path>" >&2
    exit 1
  fi
  ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST_ALIAS" "
  echo '# Project Snapshot: ${TARGET_PATH} ('\$(date -Iseconds)')'
  if [[ ! -d '${TARGET_PATH}' ]]; then
    echo 'ERROR: Remote directory not found: ${TARGET_PATH}'
    exit 1
  fi
  echo '## Disk Usage (depth 2)'
  du -h --max-depth=2 '${TARGET_PATH}' 2>/dev/null | sort -h
  echo '## Scripts (sh/sbatch/py/R/nf/smk/yaml)'
  find '${TARGET_PATH}' -maxdepth 4 -type f \( -name '*.sh' -o -name '*.sbatch' -o -name '*.slurm' -o -name '*.py' -o -name '*.R' -o -name '*.nf' -o -name '*.smk' -o -name '*.yaml' -o -name '*.yml' \) -printf '%s\t%p\n' 2>/dev/null | sort
  echo '## Notebooks (.ipynb)'
  find '${TARGET_PATH}' -maxdepth 4 -type f -name '*.ipynb' -printf '%s\t%p\n' 2>/dev/null | sort
  echo '## Large Files (>50MB, metadata only)'
  find '${TARGET_PATH}' -maxdepth 4 -type f -size +50M -printf '%s\t%p\n' 2>/dev/null | sort -nr | head -n 50
  "
else
  echo "Usage: iglg-snapshot.sh [cluster | project <remote_path>]" >&2
  exit 1
fi
