# 跨项目通用部署实战手册（华为云 ECS × 阿里云 OSS）

> **用途说明**：本文档沉淀自 `ts`（MI1602 热像测试台）与 `api.health-track`（守护仪雷达后端）多次线上排障、重构与灰度发布实战，**作为 `d:\dev\ops\dev-infra\cloud\` 唯一权威版本维护；`code/ts` 与 `code/sanjia` 通过相对链接引用本文档，不再多份拷贝**。
> **安全声明**：本文档已脱敏，不含任何明文密码、AccessKey Secret、Token 或用户隐私账号。

---

## 一、双云架构职责边界（防混淆总纲）

| 云厂商 | 职责定位 | 核心节点 / 入口 | 常见误区警告 |
| :--- | :--- | :--- | :--- |
| **华为云 ECS** (`<ECS_PUBLIC_IP>`) | **计算与业务接入唯一主节点**：承载 Nginx 反向代理、Web 前端、后端 API、WebSocket 推送及算法推理 | 域名 `anqiaokj.com`、`api.health-track.anqiaokj.com`；开发机已配置 `ssh root@<ECS_PUBLIC_IP>` 免密登录 | 不要误以为静态前端或测试台后端跑在阿里云 ECS；全部进程均在华为云 `<ECS_PUBLIC_IP>` |
| **阿里云** (`oss-cn-shanghai.aliyuncs.com`) | **纯对象存储（OSS）**：仅保存设备上报的无损原始 `.bin` 帧与离线归档 | Bucket：`anqiaokj-thermal-data`；目录规范：`thermal/<DEVICE_ID>/<YYYYMMDD>/<HHMMSS>_<hash>.bin` | 阿里云仅作为 OSS 存储使用，不负责运行业务计算或转发 Web 服务 |

---

## 二、华为云 `<ECS_PUBLIC_IP>` 核心服务拓扑速查表

### 1. MI1602 热像测试台（`D:\dev\code\ts`）
- **公网访问入口**：`https://anqiaokj.com/ts/`（Nginx 将 `/ts/` 子路径反代至本机回环 `127.0.0.1:8765`，并支持 `/ts/ws/viewer` WebSocket 升级）
- **运行程序目录**：`/opt/mi1602-viewer`
  - **关键事实**：该目录是由发布包 `mi1602-viewer-linux.tar.gz` 解压部署而成，**不是 `.git` 仓库**（也没有 `tests_unit/`），不能在线上直接执行 `git pull`！
- **持久化数据与状态目录**：`/var/lib/mi1602-viewer`（存放 `recordings/`、`oss_cache/`、`devices.json`、`analytics_configs.json`）
- **独立密钥文件**：`/etc/mi1602-viewer.env`（权限 `0600`，仅 root 可读，注入阿里云 OSS / 雷达接口所需环境变量；常规代码升级绝不覆盖此文件）
- **Python 虚拟环境**：`/opt/mi1602-viewer/venv/bin/python`
- **守护进程配置**：`/etc/systemd/system/mi1602.service`（实际启动命令以线上 systemd 为准，监听 `127.0.0.1:8765`）

### 2. 三假评估与三方核验平台（`D:\dev\code\sanjia`）
- **公网访问入口**：`https://anqiaokj.com/sanjia/`（Nginx 将 `/sanjia/` 子路径反代至 `127.0.0.1:8768`，支持 `/sanjia/ws/...`）
- **运行程序目录**：`/opt/sanjia-platform`（`venv`: `/opt/sanjia-platform/venv/bin/python`）
- **持久化数据目录**：`/var/lib/sanjia-platform`（SQLite 工单库、`recordings/`、`oss_cache/`）
- **独立密钥文件**：`/etc/sanjia-platform.env`（权限 `0600`，不覆盖）
- **守护进程服务**：`sanjia.service`（监听 `127.0.0.1:8768`）

### 3. Health-Track 守护仪云端 API（雷达 / 睡眠接口）
- **公网访问入口**：`https://api.health-track.anqiaokj.com`（本地端口 `:8000`）
- **代码目录**：`/www/wwwroot/new_api.health_track`
- **守护进程服务**：`health-api.service`
- **线上变更铁律**：若直接维护线上 API 源码，修改前必须整目录或按改动文件备份至 `/root/backups/<tag>_<YYYYMMDD>/`，使用服务自带 venv 执行语法/导入校验通过后再 `systemctl restart health-api.service`。

---

## 三、`code/ts` 项目标准构建与上线 SOP（四步法）

> `code/sanjia` 遵循同等白名单与纯净 `HEAD` 打包原则（对应 `scripts/build_linux.py` → `dist/sanjia-platform-linux.tar.gz`、`sanjia.service` 与 `127.0.0.1:8768` / `https://anqiaokj.com/sanjia/`）。

### Step 1：本地语法与单元测试校验 + 纯净 `HEAD` 白名单打包
1. **前端兼容校验**（必须 zero error、zero `?.`/`??`）：
   ```powershell
   node --check d:\dev\code\ts\src\thermal_kit\web\app.js
   Select-String -Path d:\dev\code\ts\src\thermal_kit\web\app.js -Pattern '\?\.|\?\?'
   ```
2. **全量单元测试**：
   ```powershell
   python -m unittest discover -s d:\dev\code\ts\tests_unit -v
   ```
3. **白名单检查**：
   - `scripts/build_linux.py` 使用显式 `FILES` 白名单打包运行时文件。
   - **只要新增了运行时 `.py` 模块或 `src/thermal_kit/web/*` 静态文件，必须同步写入 `scripts/build_linux.py` 的 `FILES` 列表**，否则线上运行必报 `ModuleNotFoundError` 或 404。
4. **脏工作区隔离打包（极其重要）**：
   - 若本地工作区存在其他尚未定稿的 WIP 改动，不要直接在脏工作区执行 `scripts/build_linux.py`（它会直接打包磁盘当前文件，导致半成品上线崩溃）。
   - 正确做法：仅 `git add` 经审查通过的文件并提交至 `HEAD`，随后基于 `HEAD` 创建临时纯净 worktree 构建发布包：
   ```powershell
   git -C d:\dev\code\ts worktree add --detach C:\temp\wt_head HEAD
   # （若单测校验 .env.local 存在性，可临时复制过去，切勿泄露内容）
   python -m unittest discover -s C:\temp\wt_head\tests_unit -v
   python C:\temp\wt_head\scripts\build_linux.py
   Copy-Item C:\temp\wt_head\dist\mi1602-viewer-linux.tar.gz* d:\dev\code\ts\dist\ -Force
   git -C d:\dev\code\ts worktree remove --force C:\temp\wt_head
   ```
   - 最后将更新后的 `dist/mi1602-viewer-linux.tar.gz` 与 `dist/mi1602-viewer-linux.tar.gz.sha256` 一并提交推送至 `origin/main`。

### Step 2：上传发布包到华为云临时目录
```powershell
scp -o StrictHostKeyChecking=no d:\dev\code\ts\dist\mi1602-viewer-linux.tar.gz root@<ECS_PUBLIC_IP>:/tmp/mi1602-viewer-linux.tar.gz
```

### Step 3：校验哈希、安全覆盖解压与重启
```bash
ssh -o StrictHostKeyChecking=no root@<ECS_PUBLIC_IP> "\
sha256sum /tmp/mi1602-viewer-linux.tar.gz && \
tar -xzf /tmp/mi1602-viewer-linux.tar.gz -C /opt && \
rm -f /tmp/mi1602-viewer-linux.tar.gz && \
systemctl restart mi1602.service && \
sleep 8 && \
systemctl is-active mi1602.service"
```
- **注意事项**：
  1. 解压输出大量 `implausibly old time stamp 1970-01-01 08:00:00` 属于正常现象（`build_linux.py` 构造 `TarInfo` 时使用默认 `mtime=0` 以保证构建哈希确定性）。
  2. `tar -xzf ... -C /opt` 只覆盖 `/opt/mi1602-viewer/{src,scripts,requirements.txt}`，不会破坏 `/opt/mi1602-viewer/venv`、`/etc/mi1602-viewer.env` 和 `/var/lib/mi1602-viewer` 数据。
  3. **勿轻易覆盖 `/etc/systemd/system/mi1602.service`**：仓库内模板参数（如是否开启 `--viewer-port 8080`）可能与生产机已调优的端口/Nginx 反代规则存在差异，改动 systemd 单元前必须先 `cat /etc/systemd/system/mi1602.service` 核对一致。

### Step 4：启动延迟窗口与双端健康验收
- **等待端口就绪（5~8 秒）**：`mi1602.service` 启动时会在绑定 `127.0.0.1:8765` 前执行 `catalog.scan()` 扫描 `/var/lib/mi1602-viewer` 全部 `.bin` 归档，数据量大时重启后 3 秒内 `curl` 会报 `Connection refused`（属正常启动扫描期，而非进程崩溃）。
- **必须双端验活**：
  1. 服务端回环接口：`curl -s http://127.0.0.1:8765/api/status` 与关键新接口（如 `/api/oss/periods`、`/api/datasets/timeline`）；
  2. 公网反代入口：`curl -s -o /dev/null -w "%{http_code}\n" https://anqiaokj.com/ts/` 确认返回 `200`，且页面 HTML 内包含本次升级的静态资源 `?v=...` 版本参数（排查 Nginx 缓存与反向代理可用性）。

---

## 四、跨平台开发与运维高频踩坑指南（Windows → Linux）

| 踩坑类型 | 现象 / 根因 | 标准化规避方案 |
| :--- | :--- | :--- |
| **1. Nginx 子路径 (`/ts/` / `/sanjia/`) 路由 404** | 前端写死 `/api/status`、`/static/app.js` 或 `ws://host/ws/viewer`，本地 `:8765/` 正常，一旦线上挂在子路径下就请求到域名根路径报 404 | 前端所有路径一律使用**无前导斜杠的相对路径**：`fetch("api/...")`、`href="static/..."`、`new URL("ws/...", location.href)` |
| **2. 浏览器静态强缓存与旧内核白屏** | 上线后用户浏览器仍命中旧 JS/CSS；或 360/QQ 等老旧 Chromium 极速内核遇 `?.` / `??` 整段脚本解析失败触发降级页 | ① 每次改动 HTML/JS/CSS 必须同步更新 `index.html` 的 `?v=YYYYMMDDtag`；<br>② 前端代码**禁用可选链 `?.` 与空值合并 `??`**，改用 `a && a.b`；上线前用 `node --check` 校验，确保启动标志正常置位 |
| **3. 本地 Python 3.14 vs 线上 3.11/3.12 语法报错** | 本地高版本允许 PEP 701 f-string 内嵌同种引号或反斜杠表达式，在服务器 Python 3.11 上直接 `SyntaxError` 服务起不来 | f-string 内部禁止同引号嵌套和 `\n` 等反斜杠字符，复杂逻辑先拆变量再拼接 |
| **4. Windows PowerShell 5.1 管道 UTF-8 BOM 投毒** | 使用 `@' ... '@ \| ssh root@... "bash -s"` 时，PowerShell 5.1 默认带 UTF-8 BOM (`\ufeff`) 输出，远端 bash 报 `line 1: ﻿xxx: command not found` | 多行远程脚本先写入无 BOM 的本地临时 `.py`/`.sh` 文件，再通过 `cmd /c "ssh ... /opt/.../venv/bin/python - < local_script.py"` 标准输入重定向执行 |
| **5. PowerShell 5.1 引号吞噬与不支持 `&&`** | 在 PowerShell 5.1 里写 `cmd1 && cmd2` 语法报错；或 `ssh host "python3 -c '...'"` 中内层单/双引号被提前剥离 | PowerShell 命令链统一使用 `;`（配合 `$LASTEXITCODE` 检查）；复杂远程执行优先用无 BOM 文件重定向或把 Linux 命令写进单引号外部无冲突的纯字符串 |
| **6. 远端旧版 Git 兼容问题** | 服务器老版本 `git` 不支持 `-C <path>` 参数，执行 `git -C /path ...` 报错退出 | 远程执行 git 命令一律改用 `cd <path> && git ...` |
| **7. 同秒随机哈希文件名乱序** | OSS 对象按字典序排列，同 1 秒内的帧（如 `143901_ffbbbb.bin` 与 `143901_00aaaa.bin`）按字符串顺序与实际拍摄时序相反 | 服务端索引 `.bin` 与消费实时流时，不能只按字符串排序，必须结合 `.bin` 前 10 字节 SPI 帧头内的 `timestamp_ms` 与 `frame_counter` 做二次排序 |

---

## 五、安全、密钥与隐私脱敏红线

1. **配置分离原则**：密钥与账号只允许放在服务器 `/etc/mi1602-viewer.env`、`/etc/sanjia-platform.env` 或本地 `.env` / `.env.local`（已被 `.gitignore` 忽略）；仓库中仅允许保留 `.env.example` 占位模板。
2. **零硬编码与零日志打印**：任何源码、测试脚本、发布文档与命令行日志中，严禁出现真实密码、AccessKey Secret、JWT/Bearer Token。
3. **PII 隐私剥离**：从业务库或网关拉取设备数据时（如守护仪毫米波雷达体征记录），后端归一化层与日志必须主动剥离 `account`（绑定手机号）等个人身份信息。

---

## 六、可直接粘贴到项目 `AGENTS.md` 的精简片段

```markdown
## 部署与跨云环境约束（ts / sanjia / anqiaokj）
- **云资源分工**：计算与 Web/API 服务全部运行在华为云 ECS（`<ECS_PUBLIC_IP>`，公网入口 `https://anqiaokj.com/ts/`、`https://anqiaokj.com/sanjia/` 与 `https://api.health-track.anqiaokj.com`）；阿里云仅作 OSS 存储（`anqiaokj-thermal-data` / `oss-cn-shanghai.aliyuncs.com`）。
- **部署机制（非 git 拉取）**：线上运行目录由各代码仓 `scripts/build_linux.py` 从纯净 `HEAD` worktree 白名单打包发布并解压至 `/opt/...`，重启后等待 ~8s 待目录扫描完成再同时校验回环端口与公网入口。
- **跨平台编码与反代规范**：
  1. 前端静态/API/WS 请求必须用无前导 `/` 的相对路径以兼容子路径反代，升级必改 `?v=...` 查询串，`app.js` 禁用 `?.` 与 `??`；
  2. Python 写法需兼容服务端 Python 3.11（禁止 PEP 701 f-string 内嵌同引号/反斜杠）；
  3. Windows PowerShell 5.1 禁 `&&`（用 `;`），远程脚本禁止直接用 PowerShell 管道喂 `ssh`（避免 UTF-8 BOM 破坏 bash），用 `cmd /c "ssh ... < script.py"` 传入。
- **安全红线**：严禁提交 `.env*`、打印密码/AK/SK/Token 或回传用户手机号（`account`）PII。
```
