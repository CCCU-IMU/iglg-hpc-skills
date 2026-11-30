---
name: iglg-hpc
description: >-
  Entry point and SSH/connection manager for the lab's Aliyun Beijing E-HPC Slurm cluster (IGLG / Aliyun E-HPC / login0).
  Use when the user mentions IGLG, 阿里云北京服务器, login0, lab cluster onboarding, SSH alias setup, or needs routing to Slurm submission, monitoring, OSS/data transfer, environment setup, or project docs.
---

# IGLG HPC — 集群总入口与 SSH 连接管理

用于本地 Agent（Codex / Antigravity / Claude Code / DeepSeek Harness / 豆包）通过 SSH 远程操控课题组**阿里云华北 2（北京）托管版 E-HPC Slurm 集群（`IGLG`）**，服务器端无需安装任何 Agent。

## 技能路由表

| 技能 | 适用场景 |
| --- | --- |
| **`iglg-hpc`**（本技能） | 首次接入配置、SSH 别名与连接复用排查、集群体检、总入口路由 |
| [`iglg-slurm`](../iglg-slurm/SKILL.md) | 编写与预检 `.sbatch`、单任务/数组/列表批量投递、依赖链、计算节点 Jupyter 隧道 |
| [`iglg-ops`](../iglg-ops/SKILL.md) | 查看队列与节点状态、`scancel`、日志与 OOM 排查、**超轻量任务后成本与节点回收核验** |
| [`iglg-data`](../iglg-data/SKILL.md) | `rsync`/`scp`/SFTP 传输、大文件与 `.ipynb` 保护、**阿里云 `<OSS_BUCKET>` 归档与深冷解冻、CDT/EIP 流量策略** |
| [`iglg-env`](../iglg-env/SKILL.md) | 查清与搭建 Python/conda/micromamba/R/容器等分析环境 |
| [`iglg-docs`](../iglg-docs/SKILL.md) | 本地渐进式集群/项目知识库初始化、增量刷新与自一致性检查（SC Check） |

完整硬件、队列、真实内存上限、NAS/OSS 与计费参考见 [`references/cluster-facts.md`](./references/cluster-facts.md)。

## 集群核心红线（所有操作前牢记）

1. **不要在 `login0` 跑重计算**：登录节点为 4 vCPU / 15 GiB RAM、40 GiB 系统盘，仅做 SSH、写脚本、提交作业与轻量维护。
2. **绝不省略 `-p` 分区**：默认分区 `comp*` 有 **0 台节点**，不指定分区会永久卡住。必选 `luna` / `terra` / `sol` / `astra`。
3. **绝不省略 `--mem`**：集群 `DefMemPerCPU=512`（仅 512 MB/核），且申请内存**不能超过真实可分配值**（`luna` ≤ 60G，`terra` ≤ 240G，`sol` ≤ 480G，`astra` ≤ 960G）。
4. **PowerSaving 按量计费**：计算节点空闲时为 `idle~`（¥0），提交 `sbatch` 会触发拉起按量 ECS（冷启动最长 10 分钟，作业后空闲 `120s` 自动释放）。
5. **同地域内网优先**：计算节点与 `<OSS_BUCKET>` 通信务必使用内网端点 `oss-cn-beijing-internal.aliyuncs.com`。

## 首次快速接入（课题组成员通用）

不要在脚本或文档中硬编码个人用户名与私钥路径。先运行本技能自带的初始化脚本：

```bash
bash scripts/iglg-init.sh --user <你的集群用户名> --host <LOGIN_NODE_IP> --key ~/.ssh/iglg_ed25519
```

该脚本会自动完成：
1. 校验并设置私钥权限 `chmod 600`、`~/.ssh` 权限 `700`。
2. 在 `~/.ssh/config` 中安全写入受管块 `Host iglg`（开启 `ControlMaster auto` + `ControlPersist 10m`，多条 SSH 命令毫秒级复用，且保留已有其他 Host 如 `login_www`）。
3. 生成 `~/.config/iglg-hpc/config.env` 供所有辅助脚本读取。
4. 自动执行一次非交互 SSH 连通性测试。

### 已有配置的日常体检（1 次 SSH 只读）

```bash
bash scripts/iglg-doctor.sh
```

一次性输出：`login0` 负载与磁盘、`/home` 与 `/opt` NAS 挂载、四个队列实时节点状态（确认无误开的付费节点）、当前作业与常用工具快照。

## 常见 SSH 排查

- **Permission denied / UNPROTECTED PRIVATE KEY FILE**：执行 `chmod 600 ~/.ssh/<key>` 与 `chmod 700 ~/.ssh`。
- **ControlMaster 卡死或断网后无响应**：执行 `ssh -O exit iglg` 清理旧复用 socket 再重连。
- **多次 SSH 命令不共享目录和环境变量**：涉及 `cd`、环境变量激活、建目录并提交的操作，务必合并在同一条 `ssh iglg '...'` 命令中执行。
