---
name: iglg-slurm
description: >-
  Write, pre-flight validate, and submit Slurm jobs (.sbatch) on the IGLG Aliyun E-HPC cluster (luna/terra/sol/astra).
  Covers single jobs, job arrays (--array), sample-list batching, --dependency chains, and interactive JupyterLab with SSH tunneling.
  Do NOT use solely for checking running jobs or diagnosing logs (use iglg-ops).
---

# IGLG Slurm — 作业编写、预检、投递与交互 Jupyter

在 IGLG 阿里云弹性 Slurm 集群上编写、校验并投递计算作业。每个计算节点均按量计费且在空闲 `120s` 后自动关机（`idle~`），因此**投递前静态预检 + 合理合批**是第一准则。

## 核心规则

1. **必须显式指定分区 `-p`**：`luna` / `terra` / `sol` / `astra`（默认分区 `comp` 为 0 节点）。
2. **必须显式指定 `--mem` 或 `--mem-per-cpu`**：默认仅 `512 MB/CPU`，且不得超过真实可分配上限（`luna` ≤ 60G、`terra` ≤ 240G、`sol` ≤ 480G、`astra` ≤ 960G）。
3. **必须设置 `--time`**：防止脚本死循环导致按量节点长时间计费。
4. **投递前必须先跑本地预检脚本**：

```bash
python3 scripts/iglg-sbatch-check.py path/to/job.sbatch
```

预检脚本会确定性拦截 `comp` 分区、缺失 `--mem`、内存超真实上限、公网 OSS 端点，并输出预算费用上限。

5. **省冷启动费技巧（贴合 `SuspendTime=120s`）**：
   - 多样本小任务优先用 `#SBATCH --array=1-N%2` 或 `--dependency=afterok:<jobid>` 连续衔接，避免每跑完一个样本就关机再冷启动（每次冷启动需等待并计费）。
   - 批量循环提交时在 `sbatch` 间保留 `sleep 1`。

## 模板清单（位于 `templates/`）

| 模板 | 适用场景 |
| --- | --- |
| [`templates/basic.sbatch`](./templates/basic.sbatch) | 单任务标准模板（含 `set -euo pipefail`、资源头、运行耗时记录） |
| [`templates/array.sbatch`](./templates/array.sbatch) | 基于样本表的 Slurm 数组作业（推荐用于多样本批处理） |
| [`templates/batch_from_list.sh`](./templates/batch_from_list.sh) | 按制表符分隔样本表批量生成并提交独立作业（兼容 `hnaicc_skills` 习惯） |
| [`templates/jupyter.sbatch`](./templates/jupyter.sbatch) | 在 `terra`/`luna` 启动单细胞/空间 JupyterLab 并通过 SSH 端口转发到本地浏览器 |

## 标准投递流程

1. 本地或远端准备 `.sbatch` 脚本（日志目录如 `logs/` 需先 `mkdir -p`）。
2. 运行 `python3 scripts/iglg-sbatch-check.py <job.sbatch>` 确认 `RESULT: PASS`。
3. 告知用户即将投递的分区、核数/内存、时间上限与预估费用上限，确认后在单条 SSH 命令中上传并提交：

```bash
scp job.sbatch iglg:/home/$USER/projects/<proj>/scripts/
ssh iglg 'cd /home/$USER/projects/<proj> && mkdir -p logs && sbatch scripts/job.sbatch && squeue -u $USER'
```

4. 提交后看到节点处于 `CF`（Configuring）或作业 `PD (Resources)` 属正常现象，说明阿里云正在拉起按量 ECS（最长 `ResumeTimeout=600s`，通常 1–3 分钟）。
5. 作业追踪、日志排查和完成后的轻量化成本/回收检查，转交 [`iglg-ops`](../iglg-ops/SKILL.md)。

## 在 `terra` / `luna` 启动交互式 JupyterLab

1. 使用 [`templates/jupyter.sbatch`](./templates/jupyter.sbatch) 提交到 `terra`（或 `luna`），设置明确的 `--time`（如 `04:00:00`）。
2. 节点进入 `R` 状态后查看日志获取计算节点名、端口与 token：
   ```bash
   ssh iglg 'grep -E "NODE=|PORT=|http://127.0.0.1" /home/$USER/logs/jupyter-<jobid>.out'
   ```
3. 在本机建立 SSH 隧道（经 `login0` 跳转到计算节点）：
   ```bash
   ssh -N -L <local_port>:<compute_node>:<remote_port> iglg
   ```
4. **用完立即 `scancel <jobid>`**，确认 2 分钟后计算节点回到 `idle~` 停止计费。
