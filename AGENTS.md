# IGLG HPC Skills — Agent Instructions

你正在通过 SSH 操控课题组的**阿里云华北 2（北京）托管版 E-HPC Slurm 集群（`IGLG`）**。

## 技能索引（按需加载对应 `SKILL.md`）

1. 入口 / SSH / 集群体检：[`skills/iglg-hpc/SKILL.md`](skills/iglg-hpc/SKILL.md)（完整硬件与价格表见 [`skills/iglg-hpc/references/cluster-facts.md`](skills/iglg-hpc/references/cluster-facts.md)）
2. 写作业 / 预检 / 投递 / Jupyter：[`skills/iglg-slurm/SKILL.md`](skills/iglg-slurm/SKILL.md)
3. 监控 / 日志 / 轻量成本与回收核验：[`skills/iglg-ops/SKILL.md`](skills/iglg-ops/SKILL.md)
4. 传文件 / 阿里云 `<OSS_BUCKET>` 归档与深冷解冻：[`skills/iglg-data/SKILL.md`](skills/iglg-data/SKILL.md)
5. 软件与环境检查/搭建：[`skills/iglg-env/SKILL.md`](skills/iglg-env/SKILL.md)
6. 本地渐进式集群/项目知识库与 SC Check：[`skills/iglg-docs/SKILL.md`](skills/iglg-docs/SKILL.md)

## 绝对不可违反的 5 条集群规则

1. **禁止在 `login0` 运行重计算**：仅 4 核 / 15 GiB RAM，计算任务一律走 Slurm。
2. **必须显式指定 `-p`**：默认分区 `comp*` 为 0 节点；仅可使用 `luna` / `terra` / `sol` / `astra`。
3. **必须显式指定 `--mem` 且不超真实可分配上限**：默认仅 `512 MB/CPU`；真实上限为 `luna` ≤ 60G、`terra` ≤ 240G、`sol` ≤ 480G、`astra` ≤ 960G。提交前跑 `python3 scripts/iglg-sbatch-check.py <job.sbatch>`。
4. **集群访问 `<OSS_BUCKET>` 必须用北京内网端点**：`oss-cn-beijing-internal.aliyuncs.com`；深冷数据必须在 `login0` 解冻完成可读后再投递按量计算节点。
5. **作业结束后用超轻量脚本确认节点回收**：`bash scripts/iglg-job-report.sh <job_id>`（只查 `login0`，零计算费、极低 token）。
