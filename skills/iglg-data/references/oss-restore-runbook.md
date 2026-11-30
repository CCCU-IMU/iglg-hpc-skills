# 阿里云北京 OSS（`<OSS_BUCKET>`）操作与深冷解冻手册

## 1. 端点与工具版本注意

- **Bucket**：`<OSS_BUCKET>`（华北 2 北京，本地冗余 LRS，私有，阻止公共访问）
- **内网端点（集群内必须使用，免流量费）**：`oss-cn-beijing-internal.aliyuncs.com`
- **工具版本现状**：
  - `login0` 预装的 `/opt/ossutil64` 为旧版 `v1.4.1`（2018 年），不支持部分 `v2` 子命令与深冷取回参数。
  - 建议在 `/opt` 或个人 `~/bin` 安装官方 **`ossutil` 2.x**（推荐），优先配合 ECS 实例 RAM 角色或独立项目 RAM 子账号（最小权限）使用，不要把主账号 AK/SK 写进脚本或仓库。

## 2. 常用 `ossutil` 2.x 内网命令（均在 `login0` 执行）

> 下面示例统一加上 `-e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing`（若已在 `~/.ossutilconfig` 配置为默认可省略）。

### 2.1 查看对象与存储类型
```bash
ossutil ls oss://<OSS_BUCKET>/active/ -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing
ossutil stat oss://<OSS_BUCKET>/cold/<proj>/<file> -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing
```
关注输出中的 `StorageClass`（`Standard` / `Archive` / `DeepColdArchive`）与 `X-Oss-Restore`。

### 2.2 上传归档与目录同步
```bash
# 上传到在研区（标准存储）
ossutil cp -r ./project_data/ oss://<OSS_BUCKET>/active/<proj>/ \
  -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing --update

# 上传到结题复查区（90 天自动转 Archive）
ossutil cp -r ./project_review/ oss://<OSS_BUCKET>/review/<proj>/ \
  -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing --update

# 确认长期留存的原始数据：上传到 cold/（180 天自动转深冷）或直接按深冷存储类上传
ossutil cp -r ./raw_fastq/ oss://<OSS_BUCKET>/cold/<proj>/ \
  -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing \
  --storage-class DeepColdArchive
```
> 注意：深度冷归档最低存储期为 **180 天**，不满 180 天删除或改层会按 180 天补足费用。

### 2.3 归档 / 深冷数据解冻（Restore）

先确认解冻优先级与时间窗口：
- **Archive（归档）**：约 1 分钟可读。
- **DeepColdArchive（深度冷归档）**：
  - `Standard`（标准，推荐）：约 12–48 小时，按 **48 小时** 预留；
  - `Expedited`（加急）：约 1–12 小时，费用更高；
  - `Bulk`（批量）：约 48 小时，单价最低。

**单文件或按前缀批量发起解冻（`ossutil` 2.x）**：
```bash
# 解冻单个深冷文件，保留临时可读 3 天（Standard 优先级）
ossutil restore oss://<OSS_BUCKET>/cold/<proj>/sample1_R1.fq.gz \
  --days 3 --tier Standard \
  -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing

# 按前缀批量解冻（务必先确认对象清单与体积，避免误解冻几十 TB）
ossutil restore -r oss://<OSS_BUCKET>/cold/<proj>/subset/ \
  --days 3 --tier Standard \
  -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing
```

**检查解冻是否完成**：
```bash
ossutil stat oss://<OSS_BUCKET>/cold/<proj>/sample1_R1.fq.gz \
  -e oss-cn-beijing-internal.aliyuncs.com --region cn-beijing | grep -iE "StorageClass|Restore"
```
- `ongoing-request="true"`：解冻中，**暂不可下载**。
- `ongoing-request="false", expiry-date="..."`：**已可读**，可在过期时间前通过内网拉取到 NAS 并启动计算作业。

### 2.4 导出与核对生命周期规则（只读优先）
```bash
ossutil api get-bucket-lifecycle \
  --region cn-beijing --bucket <OSS_BUCKET> --output-format raw
```
如需修改规则，先将导出 XML 与 `oss-lifecycle-iglg.xml` 合并审核后再执行 `put-bucket-lifecycle`。

## 3. 避免意外公网流量费（CDT / OSS）

1. **严禁**在计算节点或 `login0` 用公网域名 `oss-cn-beijing.aliyuncs.com` 拉取大数据。
2. 需要从本地 Mac 下载超大文件时，优先考虑是否只需要结果摘要/图件；经 `login0` 走 SSH/rsync 计入 CDT（北京每月 20 GB 免费共享额度），从本地直连 OSS 公网下载计入 OSS 外网流出费用。
3. 首次做大批量归档或解冻测试时，先拿 1–2 个小样本跑通全流程并核对账单。
