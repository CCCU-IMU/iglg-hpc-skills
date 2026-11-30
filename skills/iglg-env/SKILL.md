---
name: iglg-env
description: >-
  Inspect or set up Python, conda/micromamba, R, module, or container environments on the IGLG Aliyun E-HPC cluster.
  Use when checking installed software or preparing reproducible environments for Slurm jobs.
---

# IGLG Env — 集群软件与计算环境检查/搭建

用于在 IGLG 集群上查询已有环境或按需安装/配置项目所需的 Python、R、生信命令行工具或容器环境。

## 1. 先查询再安装（1 次只读 SSH）

```bash
ssh iglg '
for c in python3 pip conda mamba micromamba pixi R Rscript nextflow snakemake apptainer singularity docker ossutil; do
  printf "%-13s %s\n" "$c" "$(command -v $c 2>/dev/null || echo -)"
done
echo "=== /opt ==="
ls -la /opt /opt/ehpcmodulefiles /opt/ehpc_softwares 2>/dev/null || true
command -v conda >/dev/null 2>&1 && conda env list || true
command -v micromamba >/dev/null 2>&1 && micromamba env list || true
'
```

## 2. 实用原则（贴合 `login0` 与 NAS 特点）

1. **轻量安装可在 `login0`，重编译进计算节点**：
   - `login0` 只有 4 vCPU / 15 GiB RAM、40 GiB 系统盘。下载预编译二进制或轻量 conda/micromamba 装包可在 `login0` 完成；遇到大型源码编译（C++/Rust/R 大包）或超占内存的依赖求解，应提交短时 `luna` 作业执行。
2. **安装位置放在共享 NAS（`/home/<user>` 或 `/opt`），不要放本地 `/`**：
   - 仅 `/home` 和 `/opt` 会自动挂载到所有动态拉起的按量计算节点（`luna`/`terra`/`sol`/`astra`）。
   - 装在 `login0` 本地 `/usr/local` 或 `/tmp` 的东西，**计算节点看不到**！
3. **非交互式 Slurm 脚本激活方式**：
   - 计算节点跑 `sbatch` 时不会自动加载 `.bashrc` 里的交互段，务必在脚本中显式初始化（例如 `source <conda_root>/etc/profile.d/conda.sh && conda activate <env>`，或直接把环境 `bin/` 加到 `PATH`）。
4. **验证方式**：
   - 搭建或更新环境后，导出最小依赖清单（如 `conda env export --from-history` 或 `pip freeze` / `sessionInfo()`）保存在项目目录，便于复现与同步到 `iglg-docs`。
