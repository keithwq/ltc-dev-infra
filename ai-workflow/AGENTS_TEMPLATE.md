# AI 编程助手跨仓库工作流约束模板

本模板沉淀了 `d:\dev` 多仓架构中可复用到任意新项目 `AGENTS.md` 的通用工程约束：

1. **PowerShell 5.1 规范**：命令链使用 `;` 配合 `$LASTEXITCODE` 校验，不使用 `&&`；写脚本文件保持 UTF-8 无 BOM。
2. **远端部署与跨云边界**：
   - 华为云 ECS（`<ECS_PUBLIC_IP>`）为唯一计算与反代节点；阿里云（`oss-cn-shanghai.aliyuncs.com`）仅作 OSS 对象存储。
   - 完整操作步骤与排障指南统一引用 `d:\dev\ops\dev-infra\cloud\跨项目通用部署实战手册_华为云ECS与阿里云OSS.md`，避免在多个项目仓内重复拷贝导致规范漂移。
3. **前端跨内核兼容**：Nginx 子路径部署下全部使用无前导斜杠的相对路径；静态资源改版同步递增 `?v=YYYYMMDDtag`；禁用 `?.` 与 `??`，提交前执行 `node --check`。
4. **Python 跨版本兼容**：服务端源码兼容 Python 3.11.5（禁用 PEP 701 f-string 内嵌同引号或反斜杠）。
5. **安全与隐私**：严禁提交 `.env*`（`.env.example` 除外）、SQLite 数据库、`.bin` 原始热像帧、或真实参保人手机号（`account`）等 PII。
