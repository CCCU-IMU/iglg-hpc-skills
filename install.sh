#!/usr/bin/env bash
# Multi-agent installer for iglg-hpc-skills (Agent Skills Open Standard)
# Targets: Codex (~/.codex/skills), Shared Agents / dsh (~/.agents/skills),
#          Claude Code (~/.claude/skills), Antigravity (~/.gemini/config/skills),
#          Optional ~/.dsh/skills, and optional Doubao zip packaging (--package-zip).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SKILLS_SRC="${SCRIPT_DIR}/skills"
MODE="symlink"      # symlink | copy | uninstall
DRY_RUN=0
PACKAGE_ZIP=0
TARGETS="codex,agents,claude,antigravity"

SKILLS=(
  "iglg-hpc"
  "iglg-slurm"
  "iglg-ops"
  "iglg-data"
  "iglg-env"
  "iglg-docs"
)

usage() {
  cat <<'EOF'
Usage: bash install.sh [options]
  --copy                  Copy skill folders instead of symlinking (default: symlink)
  --dry-run               Preview actions without modifying files
  --uninstall             Remove iglg-* skills from selected targets
  --targets <list>        Comma-separated: codex,agents,claude,antigravity,dsh (default: codex,agents,claude,antigravity)
  --package-zip           Also export standalone zip bundles to dist/ for Doubao / web agent import
  -h, --help              Show help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --copy) MODE="copy"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --uninstall) MODE="uninstall"; shift ;;
    --targets) TARGETS="$2"; shift 2 ;;
    --package-zip) PACKAGE_ZIP=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

# Auto-include ~/.dsh/skills if user already has ~/.dsh
if [[ -d "$HOME/.dsh" ]] && [[ ",$TARGETS," != *",dsh,"* ]]; then
  TARGETS="${TARGETS},dsh"
fi

target_dir_for() {
  case "$1" in
    codex)       echo "$HOME/.codex/skills" ;;
    agents)      echo "$HOME/.agents/skills" ;;
    claude)      echo "$HOME/.claude/skills" ;;
    antigravity) echo "$HOME/.gemini/config/skills" ;;
    dsh)         echo "$HOME/.dsh/skills" ;;
    *) echo "Unknown target: $1" >&2; exit 1 ;;
  esac
}

echo "=== iglg-hpc-skills installer ==="
echo "Repo:    ${SCRIPT_DIR}"
echo "Mode:    ${MODE} (dry_run=${DRY_RUN})"
echo "Targets: ${TARGETS}"
echo ""

IFS=',' read -r -a TARGET_LIST <<< "$TARGETS"

for t in "${TARGET_LIST[@]}"; do
  [[ -z "$t" ]] && continue
  dest_root="$(target_dir_for "$t")"
  echo "-> Target [${t}]: ${dest_root}"
  if [[ "$DRY_RUN" -eq 0 && "$MODE" != "uninstall" ]]; then
    mkdir -p "$dest_root"
  fi
  for skill in "${SKILLS[@]}"; do
    src="${SKILLS_SRC}/${skill}"
    dst="${dest_root}/${skill}"
    if [[ "$MODE" == "uninstall" ]]; then
      if [[ -e "$dst" || -L "$dst" ]]; then
        if [[ "$DRY_RUN" -eq 1 ]]; then
          echo "   [dry-run] rm -rf ${dst}"
        else
          rm -rf "$dst"
          echo "   removed: ${skill}"
        fi
      fi
      continue
    fi
    if [[ ! -f "${src}/SKILL.md" ]]; then
      echo "   WARN: missing ${src}/SKILL.md, skipping" >&2
      continue
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "   [dry-run] ${MODE} ${src} -> ${dst}"
    else
      rm -rf "$dst"
      if [[ "$MODE" == "symlink" ]]; then
        ln -s "$src" "$dst"
      else
        cp -R "$src" "$dst"
      fi
      echo "   installed (${MODE}): ${skill}"
    fi
  done
done

if [[ "$PACKAGE_ZIP" -eq 1 ]]; then
  DIST_DIR="${SCRIPT_DIR}/dist"
  echo ""
  echo "-> Packaging standalone zip bundles (for Doubao / portable import): ${DIST_DIR}"
  if [[ "$DRY_RUN" -eq 0 ]]; then
    mkdir -p "$DIST_DIR"
    for skill in "${SKILLS[@]}"; do
      (cd "$SKILLS_SRC" && zip -qr "${DIST_DIR}/${skill}.zip" "$skill")
      echo "   packed: dist/${skill}.zip"
    done
    (cd "$SKILLS_SRC" && zip -qr "${DIST_DIR}/iglg-hpc-skills-all.zip" "${SKILLS[@]}")
    echo "   packed: dist/iglg-hpc-skills-all.zip"
  else
    echo "   [dry-run] zip skills -> ${DIST_DIR}/*.zip"
  fi
fi

echo ""
echo "Done. All skills keep full Agent Skills YAML frontmatter (compatible with Codex, Antigravity, Claude Code, dsh, Doubao)."
