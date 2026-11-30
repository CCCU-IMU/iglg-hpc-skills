---
name: iglg-docs
description: >-
  Initialize, incrementally refresh, and self-consistency check (SC Check) local progressive disclosure documentation for the IGLG cluster and bioinformatics projects
  (OVERVIEW/, GOTCHAS/, SSH/, PROJECTS/<name>/Research_Harness/, Results/, Workflows/, INDEX.md).
---

# IGLG Docs — 本地渐进式知识库、增量刷新与自一致性检查

完整复刻并整合 `hnaicc_skills` 的 5 项知识库工作流（集群初始化、项目初始化、集群更新、项目更新、SC Check），通过 1 次高效 SSH 快照大幅减少往返与 token 消耗。

目录骨架与 `INDEX.md` 模板见 [`references/templates.md`](./references/templates.md)。

## 模式路由

| 用户意图 | 执行模式 |
| --- | --- |
| 首次建立本地集群文档目录（`OVERVIEW/`、`GOTCHAS/`、`SSH/`） | **A. 集群初始化（Cluster Setup）** |
| 刷新现有集群文档、软件环境、目录快照 | **B. 集群增量刷新（Update Cluster）** |
| 首次为远端生信项目建立本地 `PROJECTS/<name>/` 与 `Research_Harness/` | **C. 项目初始化（Project Setup）** |
| 增量同步项目新结果、新脚本与分析进度 | **D. 项目增量刷新（Update Project）** |
| 对集群或项目更新做前后 diff 对比并保留手工批注 | **E. 自一致性检查（SC Check）** |

## A & B：集群初始化与增量刷新

1. 确定本地目标根目录（如 `<workspace>/IGLG_Cluster/`）。
2. 运行 1 次只读快照脚本收集最新集群状态：
   ```bash
   bash scripts/iglg-snapshot.sh cluster > /tmp/iglg_cluster_snapshot.txt
   ```
3. **初始化（A）**：按 [`references/templates.md`](./references/templates.md) 创建 `AGENTS.md`、`README.md`、`SSH/connection.md`（不写明文密码与私钥内容）、`GOTCHAS/README.md`、`OVERVIEW/environments.md`、`OVERVIEW/home_summary.txt`、`PROJECTS/INDEX.md`。
4. **增量刷新（B）**：只更新变化项（新软件、新项目目录、分区/配额变动），**绝不覆盖用户在 `GOTCHAS/` 或 `README.md` 中的手工笔记**。

## C & D：项目初始化与增量刷新

1. 确认项目名与远端路径（如 `/home/<user>/projects/<proj>/`）。
2. 运行 1 次项目快照收集文件清单、脚本列表与大文件体积：
   ```bash
   bash scripts/iglg-snapshot.sh project /home/<user>/projects/<proj>
   ```
3. 创建或更新本地 `PROJECTS/<proj>/`：
   - `INDEX.md`、`README.md`
   - `Research_Harness/`（`Data/`、`Design-docs/`、`Literature/`）
   - `Results/`（只同步摘要表、关键统计结果与用户同意下载的图件）
   - `Workflows/Scripts/`（小体积 `.sh`/`.sbatch`/`.py`/`.R`/`.nf`/`.smk` 脚本默认同步，方便本地 Agent 直接阅读与修改）
4. **大文件纪律**：`.h5ad`、`.bam`、`.fq.gz`、>50 MB 图件包只记录远端路径与大小，不默认下载；大 `.ipynb` 先用 `iglg-data` 的 `strip_nb.py` 剥离输出或仅录元数据。
5. 同步更新根级 `PROJECTS/INDEX.md`。

## E：自一致性检查（SC Check）

当需要确保一次文档刷新没有丢失手工内容或引入错误时执行（默认 1 轮）：

1. 创建临时对比目录 `.sc_check_temp/before/` 与 `.sc_check_temp/after/`。
2. 将更新前的受管文档备份到 `before/`。
3. 执行集群刷新（B）或项目刷新（D），把新结果同步一份到 `after/`。
4. 使用 `diff -ru .sc_check_temp/before .sc_check_temp/after` 审查每一处增删：
   - 保留真实的新增数据与状态变更；
   - 恢复任何被误删的手工批注、经验坑点或研究假设。
5. 合并确认无误后清理 `.sc_check_temp/` 并汇报变更摘要。
