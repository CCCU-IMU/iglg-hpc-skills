#!/usr/bin/env bash
# Fast 1-SSH-call read-only health check for IGLG Aliyun E-HPC cluster
set -euo pipefail

[[ -f "$HOME/.config/iglg-hpc/config.env" ]] && source "$HOME/.config/iglg-hpc/config.env"
HOST_ALIAS="${1:-${IGLG_SSH_ALIAS:-iglg}}"

ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST_ALIAS" '
echo "=== IGLG Login Node ==="
printf "Host: %s | User: %s | OS: %s\n" "$(hostname)" "$(whoami)" "$(. /etc/os-release && echo "$PRETTY_NAME")"
printf "CPU: %s cores | RAM: %s\n" "$(nproc)" "$(free -h | awk "/^Mem:/{print \$3 \"/\" \$2 \" (avail \" \$7 \")\"}")"
echo "=== Disk & NAS Mounts ==="
df -h / /home /opt | awk "NR==1 || NR>1 {printf \"%-24s %6s %6s %6s %5s %s\n\", substr(\$1,1,24), \$2, \$3, \$4, \$5, \$6}"
echo "=== Slurm Partitions (idle~ = powered off, ¥0) ==="
sinfo -a -o "%8P %5a %4D %7t %4c %8m %N"
echo "=== Active Jobs ==="
OUT=$(squeue -o "%.10i %.9P %.18j %.10u %.2t %.10M %.6D %R")
if [[ $(echo "$OUT" | wc -l) -le 1 ]]; then
  echo "(none)"
else
  echo "$OUT"
fi
echo "=== Tools Snapshot ==="
for c in sbatch sacct python3 conda mamba micromamba pixi Rscript nextflow apptainer ossutil; do
  p=$(command -v "$c" 2>/dev/null || true)
  [[ -n "$p" ]] && printf "  %-11s %s\n" "$c" "$p"
done
[[ -x /opt/ossutil64 ]] && printf "  %-11s /opt/ossutil64 (%s)\n" "ossutil64" "$(/opt/ossutil64 --version 2>/dev/null | head -n1)"
'
