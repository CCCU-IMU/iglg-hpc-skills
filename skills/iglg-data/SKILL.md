---
name: iglg-data
description: >-
  Transfer files between local Mac and IGLG cluster (rsync/scp/sftp) with large-file protection,
  and manage Aliyun Beijing OSS (<OSS_BUCKET>), NAS, ECS storage, archiving (review/cold), deep-cold restore/thaw, and CDT/EIP traffic rules.
---

# IGLG Data — 文件传输与阿里云 OSS / NAS / ECS 数据管理

负责本机与集群间的文件同步，以及阿里云华北 2（北京）存储体系（NAS `<NAS_FILESYSTEM_ID>` + OSS `<OSS_BUCKET>`）的数据分层、归档、深冷解冻与流量省钱规范。

## 1. 数据落点与流量费用决策表

| 数据场景 | 推荐位置与通道 | 费用说明 |
| --- | --- | --- |
| 脚本、代码、配置、日志、小型结果 | 登录机/NAS `/home/<user>/projects/<proj>/`（通过 `rsync`/`scp`） | 上传至 ECS 入向免费；从 `login0` 下载走 CDT（北京每月 20 GB 免费共享额度） |
| 在研原始数据、参考基因组、即读成果 | OSS `oss://<OSS_BUCKET>/active/<proj>/` | 计算/登录节点通过**内网端点** `oss-cn-beijing-internal.aliyuncs.com` 读写免流量费 |
| 结题待复查数据（90 天自动转归档） | OSS `oss://<OSS_BUCKET>/review/<proj>/` | 生命周期已启用：最后修改满 90 天转归档（Archive） |
| 长期留存原始测序数据（180 天转深冷） | OSS `oss://<OSS_BUCKET>/cold/<proj>/` | 生命周期已启用：满 180 天转深度冷归档（DeepColdArchive，最低存储期 180 天）；确认长存也可直接按深冷上传 |
| 大体积随机读写临时文件（组装/排序） | 计算节点本地/挂载工作盘（或必要时 NAS） | 作业完成后只把有效成果回传 NAS 或 `<OSS_BUCKET>` |

## 2. 本机 ↔ 集群文件传输（SSH/rsync/scp）

- **小文件与目录**：
  ```bash
  scp local_script.sh iglg:/home/$USER/projects/<proj>/scripts/
  scp iglg:/home/$USER/projects/<proj>/logs/job-123.err ./
  ```
- **大文件或增量目录（推荐 `rsync`，支持断点续传）**：
  ```bash
  rsync -avz --partial --progress ./local_dir/ iglg:/home/$USER/projects/<proj>/target/
  rsync -avz --partial --progress iglg:/home/$USER/projects/<proj>/results/ ./local_results/
  ```
- **大文件保护（复刻 `hnaicc_skills` 最佳实践）**：
  - `.h5ad`、`.bam`、`.fq.gz`、超过 50 MB 的 `.pdf` 图件目录：默认只记录远端路径和大小，**下载前先询问用户**，同时注意每月 20 GB CDT 出向免费额度。
  - **大 `.ipynb` 笔记本**：若因内嵌图表超过 10 MB，先在远端或本地用 `python3 scripts/strip_nb.py <in.ipynb> <out.ipynb>` 剥离输出单元后再下载。

## 3. 阿里云 OSS（`<OSS_BUCKET>`）归档与深冷解冻核心流程

详细命令对照（含 `ossutil` v2 与 `login0` 预装 `/opt/ossutil64` v1.4.1 差异、RAM 实例角色、MD5/SHA256 清单核验、生命周期 XML）见：
- [`references/oss-restore-runbook.md`](./references/oss-restore-runbook.md)
- [`references/oss-lifecycle-iglg.xml`](./references/oss-lifecycle-iglg.xml)

### 3.1 数据归档标准步骤（项目结题时）
1. 在 `login0` 上为待归档目录生成清单与校验值（**永久保留一份小文本清单在 NAS 和本地**，便于以后精确只解冻需要的文件，避免整桶误解冻）：
   ```bash
   find <dir> -type f | sort | xargs sha256sum > MANIFEST.sha256
   ```
2. 通过**北京内网端点** `oss-cn-beijing-internal.aliyuncs.com` 上传到：
   - `oss://<OSS_BUCKET>/review/<proj>/`（90 天后自动转归档）
   - `oss://<OSS_BUCKET>/cold/<proj>/`（180 天后自动转深冷；若确定不再近期读取，可直接指定深冷存储类上传）
3. 用 `ossutil stat` / 对象数量与大小核对无误后，再清理 NAS 副本以释放 5 TiB 空间。

### 3.2 深冷 / 归档数据解冻标准步骤（复算前，务必提前执行！）
> **绝对不要在按量计算节点里等待解冻！** 必须先在 `login0` 提交解冻请求，确认全部对象进入「已解冻可读」状态后，再提交 `sbatch` 计算作业。

1. **查清目标对象存储类型与大小**：对照 `MANIFEST.sha256` 只挑出真正需要的样本前缀/文件。
2. **在 `login0` 提交解冻（Restore）**：
   - **归档（Archive）**：通常约 1 分钟可读。
   - **深度冷归档（DeepColdArchive）**：标准取回预留 **48 小时**（`Standard`），高优先级预留 **12 小时**（`Expedited`，费用更高），低成本批量可预留 48 小时（`Bulk`）。设置合适的临时可读天数（如 `--days 3` 或 `7`），避免临时副本长期多计费。
3. **轮询解冻状态**：检查对象头 `x-oss-restore` 是否为 `ongoing-request="false"`。
4. **内网拉取并校验**：通过 `oss-cn-beijing-internal.aliyuncs.com` 拉取到 NAS 或作业工作目录，运行 `sha256sum -c` 通过后再投递 `sbatch`。

## 4. 阿里云 ECS / NAS / EIP 实用自检要点

- **ECS 配额与余额门槛**：当前配额 320 vCPU；启动任何按量计算节点要求账户现金 + 适用代金券 ≥ ¥100。
- **NAS 空间监控**：`ssh iglg 'df -h /home /opt'`（5 TiB 通用容量型年包，回收站保留 3 天；未开 KMS 加密）。
- **EIP 保有费规则**：只要 EIP 保持直接绑定在 `login0`（VPC 型 ECS），免收 EIP 保有费；切勿解绑后闲置保留。
- **OSS 生命周期修改警告**：`put-bucket-lifecycle` 是**覆盖式 API**，改动前必须先导出当前规则合并核对，切勿盲目覆盖。
