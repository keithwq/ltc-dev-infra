# `d:\dev` 多仓库工程架构设计文档（第一步：三大域拆分与链路重连）

- **日期**：2026-12-18
- **状态**：已由用户审批通过，正在实施第一步物理拆分与跨仓链路重连

## 1. 意图与背景（Intent & Why）
- **现状痛点**：此前 `d:\dev` 仅有 `ts` 与 `sanjia` 两个顶层目录，根目录无导航与跨仓规范。其中 `ts` 混杂了：① 线上 `:8765` 热像调试台与 22 个核心协议/推理模块；② 早期摸底用的 `scripts/ml_train` 训练脚本与指向失效路径的 `.venv-train`；③ 实采 `.bin` 数据与 9 组评测报告拼图；④ 原厂 `MI162.zip`、`Gemini算法研发交接包` 及与 `sanjia` 重复拷贝的跨云部署手册。
- **为什么现在必须重构**：当前线上 `v1` ONNX 权重仅为早期原型产物（`scene_v1` 仅用 2 段试拍伪标签，`action_v1` 为 100% 纯合成数据）。团队刚定稿 80+10 条正式实拍采集与验收规范，即将进入批量实拍、掩码修图、实拍跌倒训练与多轮 A/B 门禁迭代。必须在正式数据进入前，不留补丁地把 `d:\dev` 拆清为 **代码仓库群（`code/`） + 研究仓库（`research/`） + 工具与基建仓（`ops/`）**，并将“训练工作台（`train-workbench`）”独立成与 `ts`、`sanjia`、`swj` 平级的代码仓，为紧接着第二步开发可视化标注与训练工作台打下干净底座。

## 2. 目标、非目标与反目标（Goals, Non-Goals, Anti-Goals）
### Goals
1. 建立 `d:\dev\{code, research, ops}` 三大顶层域（纯英文 ASCII 目录名）及根目录 `README.md` / `AGENTS.md` 全局导航与端口/流转契约。
2. 将 `ts` 瘦身为纯粹的现场采集/调试工作台与算法推理底座（`code/ts`），保留原 `.git` 历史与 GitHub 远端连接。
3. 建立独立 `code/train-workbench` Git 仓，迁入原 `ml_train` 模块与工具链单测，用本机 `uv` 托管的 `Python 3.12.12` 重建可用 `.venv`，并打通跨仓读取 `research/` 数据与一键发布合格 `.onnx` 权重到 `ts → sanjia` 的链路。
4. 建立独立 `research/mi1602-ltc-ml` Git 仓，收拢采集训练规范（`specs/`）、物理隔离的数据集（`datasets/{train_batches, holdout_eval, annotations}`）与历次评测报告（`experiments/`）。
5. 建立独立 `ops/dev-infra` Git 仓，固化环境安装脚本与依赖锁（`env/`）、跨云部署唯一真值手册（`cloud/`）、AI 协作规则（`ai-workflow/`）与原厂/交接历史归档（`archives/`）。
6. 将 `sanjia` 迁入 `code/sanjia` 并改为相对路径自动定位 `../ts`，同时预留 `code/swj` 上位机标准仓位。

### Non-Goals（第一步不做）
- 不开发 `train-workbench` 的浏览器可视化掩码画笔 UI 与实拍跌倒训练新算法（归入第二步专项设计开发）。
- 不修改 `ts` 或 `sanjia` 的线上业务功能/Web 前端，不重启华为云生产服务。

### Anti-Goals（红线）
- 绝不混放 `ASH01202_20261216_135208` 留出集与常规训练集。
- 绝不丢失 `.env.local`、`sanjia.db` 或本地 `.bin` 实采样本，且绝不将密钥、数据库或 `.bin` 原始帧提交进任何 Git 仓。
- 绝不对 `code/ts` 执行 `git filter-repo` 等改写远端历史的操作；未经用户明确指令不执行 `git push`。

## 3. 架构方案对比与选定（Approaches）
| 方案 | 核心做法 | 权衡取舍 | 结论 |
| :--- | :--- | :--- | :---: |
| **方案 A（选定）** | 可运行软件归 `code/{ts, train-workbench, sanjia, swj}`，规范/数据/实验归 `research/`，环境/运维/归档归 `ops/` | 代码仓全部轻量纯粹，`train-workbench` 可作为独立软件工程演进；通过默认相对路径 `../../research/mi1602-ltc-ml` 自动绑定数据 | **已选定** |
| **方案 B** | 把 `train-workbench` 塞进 `research/` 内部 | 工具源码与每日实验报告混在同一 Git 仓，长期仍会退化为大杂烩 | 不选 |
| **方案 C** | 再额外拆出第 5 个底层 `code/thermal-core` pip 包仓 | 破坏 `sanjia` 单包自包含私有化交付原则与现有 `build_linux.py` 打包链路 | 不选 |

## 4. 已拍板架构与各仓职责（The Decided Design）

```text
d:\dev\
├── README.md                              # 工作区全景导航（中文对照、端口表、跨仓命令速查）
├── AGENTS.md                              # 全局 AI 协作总纲与跨仓路径/安全红线
├── code\                                  # 【一、代码仓库群】
│   ├── ts\                                # (:8765) 现场测试与采集工作台 + 推理内核 [保留原 .git 与 GitHub origin]
│   ├── train-workbench\                   # (:8769 预留) 训练与标注工作台 [新建独立 Git 仓 + uv Py3.12 .venv]
│   ├── sanjia\                            # (:8768) 长护险“三假”三方评估工作台 [保留原 .git 与 data/sanjia.db]
│   └── swj\                               # 上位机代码仓标准槽位（预留 README，暂不建空 .git 免挡 git clone）
├── research\                              # 【二、研究仓库】
│   └── mi1602-ltc-ml\                     # [新建独立 Git 仓]
│       ├── specs\                         # 01采集手册(md/html/pdf)、01B记录表、02训练验收SOP、90条清单、ML设计文档
│       ├── datasets\                      # (.gitignore 忽略 *.bin，仅提交 DATASET_REGISTRY.md 与目录契约)
│       │   ├── train_batches\             # 迁入 20261214、20261216_1011_1031、20261216_135110
│       │   ├── holdout_eval\              # 物理隔离迁入留出集 ASH01202_20261216_135208
│       │   └── annotations\               # 人工掩码与动作区间真值目录
│       └── experiments\                   # 迁入原 ts/reports/ 下全部 9 组体检与 v1 A/B 基准评测报告
└── ops\                                   # 【三、工具与基建仓库】
    └── dev-infra\                         # [新建独立 Git 仓]
        ├── env\                           # requirements-train.lock.txt、setup_envs.ps1、Python/uv/PS5.1 踩坑记录
        ├── cloud\                         # 唯一权威版《华为云ECS与阿里云OSS跨项目部署实战手册》
        ├── ai-workflow\                   # AGENTS_TEMPLATE.md 跨仓工作流约定
        ├── docs\                          # 本工作区架构设计文档与实施计划
        └── archives\                      # 原厂 MI162.zip（本地不入库）与 Gemini算法研发交接包/
```
