# 渐进式知识库目录结构与模板

## 1. 集群级目录骨架

```text
IGLG_Cluster/
├── AGENTS.md                  # 本目录的 Agent 导航入口（指向 OVERVIEW/ 与 PROJECTS/）
├── README.md                  # 集群一句话概况、当前状态与常用命令
├── SSH/
│   └── connection.md          # SSH 别名、login0 IP、挂载路径说明（严禁存放私钥/密码）
├── GOTCHAS/
│   └── README.md              # 踩坑记录（comp 0节点、DefMemPerCPU=512、真实内存上限、¥100 余额门槛等）
├── OVERVIEW/
│   ├── INDEX.md
│   ├── environments.md        # Python/conda/R/容器与 /opt 软件清单
│   └── home_summary.txt       # 远端家目录与共享盘有限深度快照
└── PROJECTS/
    └── INDEX.md               # 所有远端项目的总索引表
```

## 2. 项目级目录骨架（`PROJECTS/<project>/`）

```text
PROJECTS/<project>/
├── INDEX.md                   # 本项目文件导航 + "何时读取" 表
├── README.md                  # 一句话目标、样本量、当前里程碑、下一步
├── Research_Harness/
│   ├── INDEX.md
│   ├── Data/
│   │   ├── INDEX.md
│   │   ├── inhouse_data.md    # 自测数据（NAS 路径 + <OSS_BUCKET> 归档路径 + SHA256 清单位置）
│   │   └── public_data.md     # 公共数据集来源与版本
│   └── Design-docs/
│       ├── INDEX.md
│       ├── Hypotheses/INDEX.md
│       └── Story-line/INDEX.md
├── Results/
│   ├── INDEX.md               # 结果目录树、细胞/样本汇总、关键图表清单（大文件仅录远端路径）
│   └── ...
└── Workflows/
    ├── INDEX.md               # 分析流程图（ASCII/Mermaid）、脚本清单与对应环境
    └── Scripts/               # 从远端同步的小脚本（.sbatch/.sh/.py/.R/.nf/.smk）
```

## 3. `INDEX.md` 标准格式

每个目录的 `INDEX.md` 保持精简，包含：
1. 上级链接（`[← Parent](../INDEX.md)`）与本层一句话说明；
2. 文件/子目录清单表（文件名、大小/状态、**何时读取**）；
3. 远端集群对应路径（`iglg:/home/<user>/...`）及最后刷新日期。
