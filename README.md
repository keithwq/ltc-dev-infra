# `dev-infra` — 工具环境、跨云运维与归档基建仓

本仓库位于 `d:\dev\ops\dev-infra`，统一维护工作区跨项目的环境初始化、部署规范、AI 工作流模板及静态历史归档。

## 目录结构

```text
ops/dev-infra/
├── env/               # Python 3.14/3.12 (uv) 依赖锁、setup_envs.ps1 一键配置与工具链踩坑记录
├── cloud/             # 跨项目通用部署实战手册（华为云 ECS × 阿里云 OSS 唯一权威真值）
├── ai-workflow/       # AGENTS.md 通用约束模板与跨仓协同规范
├── docs/              # 全局工作区架构设计（specs/）与实施计划（plans/）
└── archives/          # 原厂 MI162.zip（本地不入库）与早期算法研发交接包归档
```

## 常用操作

- **检查并重建训练虚拟环境（`code/train-workbench/.venv`）**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File d:\dev\ops\dev-infra\env\setup_envs.ps1
  ```
- **查看跨云部署手册**：[跨项目通用部署实战手册_华为云ECS与阿里云OSS.md](cloud/跨项目通用部署实战手册_华为云ECS与阿里云OSS.md)
