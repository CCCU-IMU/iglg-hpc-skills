# iglg-hpc-skills

面向课题组**阿里云华北 2（北京）托管版 E-HPC Slurm 集群（`IGLG`）**的现代 Agent Skills 工具套件。  
让本机上的 AI Agent（**Codex、Antigravity、Claude Code、DeepSeek Harness (`dsh`)、豆包**）通过 SSH 安全高效地操控远程服务器，**无需在服务器端安装任何 Agent**。

> 设计参考了 [`BrainStOrmics/hnaicc_skills`](https://github.com/BrainStOrmics/hnaicc_skills) 的完整工作流闭环，去除旧版规范残留（如剥离 frontmatter、路径失效、12 份重复文档），并针对阿里云 **PowerSaving 弹性 Slurm + 5 TiB 共享 NAS + OSS 分层与深冷存储**深度重构。

---

## 一、1 分钟快速接入（课题组成员通用）

```bash
# 1. 克隆仓库（或直接进入本目录）
cd /path/to/iglg-hpc-skills

# 2. 一键同步 Skills 到本地所有主流 Agent（默认软链，改源码即同步生效）
bash install.sh

# 3. 个人 SSH 快速配置（配置 ControlMaster 免重复握手，不硬编码个人账号与服务器地址）
bash scripts/iglg-init.sh --user <你的集群用户名> --host <LOGIN_NODE_IP> --key ~/.ssh/iglg_ed25519

# 4. 只读体检集群（1 次 SSH，零计算费用）
bash scripts/iglg-doctor.sh
```

### 各 Agent 支持与安装路径

| Agent | 自动加载路径 | 安装方式 |
| --- | --- | --- |
| **Codex**（主力） | `~/.codex/skills/` + `~/.agents/skills/`（含 `agents/openai.yaml`） | `bash install.sh` 自动软链 |
| **Antigravity** | `~/.gemini/config/skills/` + `.agents/skills/` | `bash install.sh` 自动软链 |
| **Claude Code** | `~/.claude/skills/`（保留完整 YAML frontmatter） | `bash install.sh` 自动软链 |
| **DeepSeek Harness (`dsh`)** | `~/.agents/skills/`（如存在 `~/.dsh/` 亦自动同步） | `bash install.sh` 自动软链 |
| **豆包（Doubao / Agent 平台）** | 标准 `SKILL.md` 目录或 `.zip` 包导入 | `bash install.sh --package-zip` 导出至 `dist/` |

---

## 二、6 个模块化 Skill（复刻 `hnaicc_skills` 全能力 + 阿里云增强）

| Skill | 职责与核心升级 |
| --- | --- |
| [`iglg-hpc`](skills/iglg-hpc/SKILL.md) | 入口路由、SSH `ControlMaster` 快速初始化、集群只读体检与单源事实表 [`cluster-facts.md`](skills/iglg-hpc/references/cluster-facts.md) |
| [`iglg-slurm`](skills/iglg-slurm/SKILL.md) | `.sbatch` 模板（单任务 / `--array` / 列表批量 / `terra` Jupyter 隧道）+ **本地确定性预检器 `iglg-sbatch-check.py`**（自动拦 `comp` 0 节点、拦漏 `--mem`、拦超真实内存上限、算预估费用上限） |
| [`iglg-ops`](skills/iglg-ops/SKILL.md) | 队列与 `idle~` 电源监控、`scancel`、日志/OOM 排查、**超轻量任务后成本与节点回收报告 `iglg-job-report.sh`**（1 次只读 `sacct`+`sinfo`，零计算开销、4 行低 token 输出） |
| [`iglg-data`](skills/iglg-data/SKILL.md) | `rsync`/`scp` 大文件保护与 `.ipynb` 剥离输出 + **阿里云 `<OSS_BUCKET>` 内网归档（`active`/`review`/`cold`）、深冷解冻手册与 CDT/EIP 流量策略** |
| [`iglg-env`](skills/iglg-env/SKILL.md) | 远程 Python/conda/micromamba/R/容器环境查询与搭建（遵循 NAS 共享挂载与登录节点轻载原则） |
| [`iglg-docs`](skills/iglg-docs/SKILL.md) | 本地渐进式知识库：集群初始化、项目 `Research_Harness` 初始化、增量刷新、自一致性检查（SC Check）+ 1 次 SSH 快照脚本 |

---

## 三、常用脚本速查（位于 [`scripts/`](scripts/)）

```bash
bash scripts/iglg-init.sh --user <user> --host <ip> --key ~/.ssh/iglg_ed25519  # 首次接入配置
bash scripts/iglg-doctor.sh                                         # 集群健康体检
python3 scripts/iglg-sbatch-check.py path/to/job.sbatch             # 提交前预检与估费
bash scripts/iglg-status.sh                                         # 查看队列与节点是否 idle~
bash scripts/iglg-job-report.sh <job_id>                            # 作业后超轻量成本+回收+报错摘要
python3 scripts/strip_nb.py big.ipynb small.ipynb                   # 剥离大 notebook 输出
bash scripts/iglg-snapshot.sh cluster                               # 采集集群/项目快照
```

## 四、测试验证

```bash
bash tests/run-tests.sh           # 本地结构、语法与预检器单元测试
bash tests/run-tests.sh --live    # 额外执行 login0 只读连通性与只读脚本测试（零计算费）
```
