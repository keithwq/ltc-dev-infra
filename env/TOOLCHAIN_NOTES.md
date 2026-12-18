# 工具链、Python 环境与跨平台踩坑指南

## 1. 本机双 Python 环境分工

| 用途 | 解释器 / 虚拟环境 | 管理方式 | 核心依赖 | 备注 |
| :--- | :--- | :--- | :--- | :--- |
| **`code/ts` & `code/sanjia` 运行与单测** | 全局 `C:\Program Files\Python314\python.exe` (`Python 3.14.3`) | 系统 Python / `pip` | `aiohttp`, `numpy`, `pillow`, `onnxruntime` | 与服务器纯运行时一致，轻量快速 |
| **`code/train-workbench` 训练与评测** | `d:\dev\code\train-workbench\.venv` (`Python 3.12.12`) | `uv` 托管 Python 3.12 (`uv python list --only-installed`) | `torch==2.15.0+cpu`, `onnx==1.23.2`, `onnxscript==0.7.2`, `onnxruntime==1.32.0`, `numpy==2.5.5`, `pillow==13.0.0` | 锁定包清单见 `requirements-train.lock.txt` |

### 为什么曾经出现 `No Python at D:\software\Python312\python.exe`？
- 早期的 `ts\.venv-train\pyvenv.cfg` 指向 `D:\software\Python312`，该路径在本机重装或清理后已不存在。
- 重组后统一改为由 `uv` 托管的 `cpython-3.12.12`（位于 `%APPDATA%\uv\python\`）创建 `d:\dev\code\train-workbench\.venv`，可通过 `env/setup_envs.ps1` 一键重建，不再依赖手工安装目录。

## 2. 常用前端与工具检查命令

- **Node.js 语法兼容检查**（`ts` 与 `sanjia` 前端严禁使用 `?.` 和 `??`）：
  ```powershell
  node --check d:\dev\code\ts\src\thermal_kit\web\app.js
  node --check d:\dev\code\sanjia\src\sanjia\web\app.js
  ```
- **重建训练虚拟环境**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File d:\dev\ops\dev-infra\env\setup_envs.ps1
  ```

## 3. Windows PowerShell 5.1 高频踩坑与规避

1. **禁止使用 `&&` / `||`**：PowerShell 5.1 不支持 bash 命令链，统一用 `;` 并检查 `$LASTEXITCODE`。
2. **禁止 PowerShell 管道带 BOM 喂给 `ssh`**：`Out-File -Encoding UTF8` 与 `@' ... '@ | ssh ...` 会附带 UTF-8 BOM (`\ufeff`) 导致远端 bash 报 `command not found`。多行远程脚本先写无 BOM UTF-8 临时文件，再用 `cmd /c "ssh ... < script.py"` 传入。
3. **本地 Python 3.14 vs 服务端 Python 3.11/3.12 兼容**：禁止在业务代码中写 PEP 701（Python 3.12+ 才支持）的 f-string 内嵌同种引号或反斜杠表达式。
4. **ASCII 目录名约定**：所有仓库与数据目录名统一用纯英文（如 `code/ts`, `research/mi1602-ltc-ml`），避免 PyTorch / ONNX / C++ 扩展在 Windows 中文路径下出现编码或加载异常。
5. **华为云生产环境（CentOS 7 / `glibc 2.17` + Python 3.11.5）依赖锁**：`onnxruntime` 在 `glibc 2.17` 下最高可用轮子为 `1.16.3`（基于 NumPy 1.x 编译），因此生产机 `venv` 必须固定 `onnxruntime==1.16.3` + `numpy==1.26.4`（`numpy>=1.26,<2.0`），避免 NumPy 2.x 触发 `_ARRAY_API` 导入失败。
