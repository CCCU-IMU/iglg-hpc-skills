---
name: iglg-ops
description: >-
  Monitor Slurm jobs and node power states, cancel jobs, diagnose .out/.err logs and OOM/failures,
  and run ultra-lightweight post-job cost and idle~ node-release verification on the IGLG cluster.
  Do NOT use for writing/submitting new job scripts (use iglg-slurm).
---

# IGLG Ops — 作业监控、日志排查与超轻量成本/回收核验

以最少 SSH 调用、零计算节点开销、最低 token 消耗完成队列巡检、报错诊断与作业后核验。

## 1. 快速状态巡检（1 次 SSH）

```bash
bash scripts/iglg-status.sh
```

输出四队列节点电源状态与当前作业表：
- **`idle~`**：已关机释放，**¥0/小时**（正常空闲态）。
- **`alloc#` / `idle#` / `CF`**：正在冷启动 ECS（最长 `ResumeTimeout=600s`）。
- **`alloc` / `mix` / `idle`（无 `~`）**：计算节点开机计费中；空闲 `120s` 后会自动回到 `idle~`。

## 2. 作业完成后超轻量成本与回收报告（推荐默认动作）

```bash
bash scripts/iglg-job-report.sh <job_id>
```

**设计原则**：
- 仅在 `login0` 上执行 **1 次只读 `sacct` + `sinfo`**，**不占用任何计算节点、不产生计算费用**。
- 仅输出 **4 行紧凑摘要**（极省 token）：作业状态与退出码、运行时长与 `MaxRSS`、本机计算的预估费用（含教师五折/标价与 2 分钟空闲释放缓冲）、目标分区是否已全部回到 `idle~`。
- 若作业非 `COMPLETED`，自动仅拉取 `.err` 末尾 20 行（`--tail N` 可调），避免把兆级日志灌进上下文。

> 若需要与阿里云实际出账对账（如首次验证教师五折是否命中），再到阿里云「费用与成本 → 账单明细」抽查即可，无需频繁调云 API。

## 3. 常见作业故障快速诊断

| 现象 / `sacct` 状态 | 常见原因 | 排查与修复 |
| --- | --- | --- |
| `OUT_OF_MEMORY` / `ExitCode 0:125` / `SIGKILL (9)` | 漏写 `--mem`（命中 `DefMemPerCPU=512M`）或峰值超过申请值 | 查 `sacct` 的 `MaxRSS`，按峰值 ×1.3 调高 `--mem` 或升级分区（注意不超过分区真实上限） |
| `TIMEOUT` | 超过 `--time` | 调大 `--time` 或拆分数组作业并加断点续跑 |
| 长时间 `PD (Resources)` / 扩容失败 | 1) 账户现金+代金券余额 < ¥100；2) 分区满配；3) 可用区库存不足 | 检查扩容日志或阿里云费用余额；确认未误投到 0 节点的 `comp` 分区 |
| `PENDING` 但 `Nodes=0` | 误投默认分区 `comp` | `scancel <job_id>` 后加 `-p luna` 重投 |
| 作业完成后节点超过 5 分钟仍未变 `idle~` | 存在残留作业或 E-HPC 缩容延迟 | 先用 `squeue` 确认无排队任务，必要时在 E-HPC 控制台确认节点释放 |

## 4. 作业控制命令

```bash
ssh iglg 'scancel <job_id>'                  # 取消单个作业
ssh iglg 'scancel -u $USER -t PENDING'       # 仅取消排队中的作业
ssh iglg 'scontrol show job <job_id>'        # 查看作业详情与日志路径
ssh iglg 'sacct -u $USER -S today --format=JobID,JobName%18,Partition,State,Elapsed,MaxRSS,ExitCode'
```
