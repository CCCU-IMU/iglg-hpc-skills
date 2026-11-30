#!/usr/bin/env bash
# Quick onboarding for IGLG Aliyun E-HPC cluster (ControlMaster SSH + config.env)
set -euo pipefail

ALIAS="iglg"
HOST=""
PORT="22"
USER_NAME=""
KEY_PATH="$HOME/.ssh/iglg_ed25519"
OSS_BUCKET="your-oss-bucket"
SKIP_TEST=0

usage() {
  cat <<'EOF'
Usage: iglg-init.sh [options]
  --user <username>     Cluster SSH username (e.g. alice)
  --host <ip/host>      Login node IP or hostname (required, e.g. 1.2.3.4)
  --key <path>          SSH private key path (default: ~/.ssh/iglg_ed25519)
  --port <port>         SSH port (default: 22)
  --alias <name>        SSH config Host alias (default: iglg)
  --oss-bucket <name>   Beijing OSS bucket name (default: your-oss-bucket)
  --no-test             Skip live SSH connection test
  -h, --help            Show help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --user) USER_NAME="$2"; shift 2 ;;
    --key) KEY_PATH="$2"; shift 2 ;;
    --host) HOST="$2"; shift 2 ;;
    --port) PORT="$2"; shift 2 ;;
    --alias) ALIAS="$2"; shift 2 ;;
    --oss-bucket) OSS_BUCKET="$2"; shift 2 ;;
    --no-test) SKIP_TEST=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

if [[ -z "$USER_NAME" ]]; then
  read -r -p "Cluster username: " USER_NAME
fi
if [[ -z "$USER_NAME" ]]; then
  echo "Error: --user is required." >&2
  exit 1
fi
if [[ -z "$HOST" ]]; then
  read -r -p "Login node IP/host: " HOST
fi
if [[ -z "$HOST" ]]; then
  echo "Error: --host is required." >&2
  exit 1
fi

KEY_PATH="${KEY_PATH/#\~/$HOME}"
if [[ ! -f "$KEY_PATH" ]]; then
  echo "Warning: private key not found at $KEY_PATH (you can place it later and chmod 600)." >&2
else
  chmod 600 "$KEY_PATH"
fi

mkdir -p "$HOME/.ssh/sockets" "$HOME/.config/iglg-hpc"
chmod 700 "$HOME/.ssh" "$HOME/.ssh/sockets"

SSH_CFG="$HOME/.ssh/config"
touch "$SSH_CFG"
chmod 600 "$SSH_CFG"

BLOCK_START="# >>> iglg-hpc-skills (${ALIAS}) >>>"
BLOCK_END="# <<< iglg-hpc-skills (${ALIAS}) <<<"

# Remove existing managed block if present, preserving all other hosts (e.g. login_www)
python3 - "$SSH_CFG" "$BLOCK_START" "$BLOCK_END" "$ALIAS" "$HOST" "$PORT" "$USER_NAME" "$KEY_PATH" <<'PY'
import sys, re

cfg_path, start, end, alias, host, port, user, key = sys.argv[1:]
with open(cfg_path, "r", encoding="utf-8") as f:
    text = f.read()

pattern = re.compile(re.escape(start) + r".*?" + re.escape(end) + r"\n?", re.S)
text = pattern.sub("", text).rstrip()

block = f"""{start}
Host {alias}
    HostName {host}
    Port {port}
    User {user}
    IdentityFile {key}
    IdentitiesOnly yes
    ServerAliveInterval 60
    ServerAliveCountMax 3
    ControlMaster auto
    ControlPath ~/.ssh/sockets/%r@%h-%p
    ControlPersist 10m
{end}
"""

new_text = (text + "\n\n" + block) if text else block
with open(cfg_path, "w", encoding="utf-8") as f:
    f.write(new_text)
PY
chmod 600 "$SSH_CFG"

CFG_ENV="$HOME/.config/iglg-hpc/config.env"
cat > "$CFG_ENV" <<EOF
IGLG_SSH_ALIAS="${ALIAS}"
IGLG_HOST="${HOST}"
IGLG_PORT="${PORT}"
IGLG_USER="${USER_NAME}"
IGLG_KEY="${KEY_PATH}"
IGLG_REMOTE_HOME="/home/${USER_NAME}"
IGLG_REMOTE_PROJECTS="/home/${USER_NAME}/projects"
IGLG_OSS_BUCKET="${OSS_BUCKET}"
IGLG_OSS_REGION="cn-beijing"
IGLG_OSS_INTERNAL_ENDPOINT="oss-cn-beijing-internal.aliyuncs.com"
IGLG_PRICE_MULTIPLIER="0.5"
EOF
chmod 600 "$CFG_ENV"

echo "Configured SSH alias '${ALIAS}' in ${SSH_CFG}"
echo "Saved user config to ${CFG_ENV}"

if [[ "$SKIP_TEST" -eq 0 ]]; then
  echo "Testing SSH connection to ${ALIAS}..."
  ssh -o BatchMode=yes -o ConnectTimeout=10 "$ALIAS" 'printf "OK host=%s user=%s home=%s\n" "$(hostname)" "$(whoami)" "$HOME"'
fi
