# IGLG 集群核心事实表（Single Source of Truth）

> 实测验证时间：2026-11-30（通过 `login0` 只读探测与阿里云控制台确认）

## 1. 基础信息

| 项 | 值 |
| --- | --- |
| 地域 / 可用区 | 华北 2（北京） / 可用区 L |
| 集群名称 / ID | `IGLG` / `<CLUSTER_ID>`（托管版 E-HPC Slurm） |
| 调度器 | Slurm `22.05.8`（`slurmdbd` 记账已启用，`sacct` 可用） |
| 登录节点 | `login0`（`<LOGIN_ECS_ID>`，`ecs.g9a.xlarge`，4 vCPU / 15 GiB RAM，40 GiB ESSD PL0，Ubuntu 24.04.5 LTS，包年 1 年） |
| 公网 EIP | `<LOGIN_NODE_IP>`（TCP 22 公网直连；出向流量按账号 CDT 计费口径，北京每月 20 GB 免费共享额度，入向免费） |
| VPC / 交换机 | `<VPC_NAME>`（`<VPC_CIDR>`）；4 个独立交换机 |
| ECS 账号配额 | 320 vCPU（新建按量 ECS 要求阿里云账户现金余额 + 适用代金券 ≥ ¥100） |

## 2. 共享存储与对象存储

| 存储 | 标识符 / 路径 | 说明 |
| --- | --- | --- |
| 共享 NAS | `<NAS_FILESYSTEM_ID>`（北京 5 TiB 通用容量型年包，已生效） | 挂载至 `/home`、`/opt`（NAS 根在 `/ehpcdata`）；放家目录、代码、脚本、日志、软件环境与在研中间文件；回收站 3 天 |
| 对象存储 OSS | `<OSS_BUCKET>`（`cn-beijing`，标准存储，本地冗余，私有，阻止公共访问） | 内网端点：`oss-cn-beijing-internal.aliyuncs.com`（集群内网读写免费） |
| OSS 生命周期 | `active/`（保持标准）· `review/`（90 天转归档）· `cold/`（180 天转深度冷归档） | 两条转层规则已启用；深度冷归档最低存储期 180 天 |

## 3. Slurm 分区、真实可分配上限与计费参考

> **关键配置**：`SelectType=select/cons_tres`、`CR_CPU_MEMORY`、`DefMemPerCPU=512`（不写 `--mem` 默认仅 512 MB/核）；`ResumeTimeout=600s`、`SuspendTime=120s`；默认分区 `comp*` 有 **0 节点**，严禁使用。

| 分区 | 节点名与上限 | 机型 SKU | vCPU / 节点 | 标称内存 | Slurm 真实可分配内存 | 推荐 `--mem` 上限 | 标价 / 节点小时 | 教师五折 / 节点小时 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `luna` | `luna[001-002]`（2） | `g9i.4xlarge` | 16 | 64 GiB | `62,888 MB` | `60G` | ¥4.0607 | ¥2.03035 |
| `terra` | `terra[001-002]`（2） | `r9i.8xlarge` | 32 | 256 GiB | `253,352 MB` | `240G` | ¥10.6666 | ¥5.33330 |
| `sol` | `sol001`（1） | `r9i.16xlarge` | 64 | 512 GiB | `507,304 MB` | `480G` | ¥21.2491 | ¥10.62455 |
| `astra` | `astra001`（1） | `r9i.32xlarge` | 128 | 1 TiB | `1,015,208 MB` | `960G` | ¥42.4143 | ¥21.20715 |

## 4. 典型生信任务推荐起步分区

- **常规转录组、代谢组、单样本 WGS 比对/变异鉴定、GWAS**：优先 `luna`（16 核 / ≤60G），按样本并发或使用 `--array`。
- **Cell Ranger / Space Ranger、单细胞/空间 Jupyter 交互分析、大队列合并**：`terra`（32 核 / ≤240G）。
- **高覆盖 HiFi 组装（hifiasm）、超大规模单细胞整合**：`sol`（64 核 / ≤480G）。
- **T2T / ONT 超长读纠错 / Verkko 峰值 > 500 GiB**：`astra`（128 核 / ≤960G，按需兜底）。
