#!/usr/bin/env bash
# Compact 1-SSH-call Slurm queue & node power state check (zero compute cost)
set -euo pipefail

[[ -f "$HOME/.config/iglg-hpc/config.env" ]] && source "$HOME/.config/iglg-hpc/config.env"
HOST_ALIAS="${1:-${IGLG_SSH_ALIAS:-iglg}}"

ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST_ALIAS" '
echo "=== Nodes (idle~ = off, ¥0 | idle/alloc/mix = billed) ==="
sinfo -a -o "%7P %4D %8t %4c %8m %N" | grep -v "^comp"
echo "=== Queue ==="
Q=$(squeue -o "%.10i %.7P %.20j %.12u %.2t %.10M %.10l %.4D %R")
if [[ $(echo "$Q" | wc -l) -le 1 ]]; then
  echo "(no active jobs)"
else
  echo "$Q"
fi
'
