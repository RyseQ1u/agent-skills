---
name: codebuddy-delegate
description: >-
  Delegate coding, scripting, documentation, or investigation tasks to the local
  CodeBuddy CLI (`codebuddy`) with dynamic model routing, reasoning effort,
  context window control, and permission scoping. Use when the user asks to run,
  hand off, or execute a task using CodeBuddy CLI.
---

# CodeBuddy CLI 任务委派规范

> Author: [RyseQ1u](https://github.com/RyseQ1u)

当用户要求通过本机 `codebuddy` CLI 执行任务时，由主 Agent 作为编排者（Orchestrator），按本规范选择模型、思考程度、上下文长度与权限，调用 `codebuddy` 执行，并在完成后独立核验结果。

## 1. 可用模型白名单

除非用户在当次对话中明确指定其他模型，否则**仅允许**使用以下模型：

| 模型 ID | 定位 | 典型用途 |
| :--- | :--- | :--- |
| `hy4-flash` | 免费轻量模型 | 简单修改、文档编辑、常规脚本、快速检索与低成本迭代 |
| `deepseek-v4.1-flash` | 主力代码/推理模型 | 中高难度编码、复杂脚本、跨文件重构、疑难排障 |

> 后续如有新增可用模型，直接补充到此表即可。

## 2. 难度分级与参数路由表

根据任务复杂度自动选择档位；**用户显式指定的模型、思考程度或上下文长度永远优先**。

| 难度档位 | 适用场景 | `--model` | `--effort` | `--autocompact` | `--max-turns` |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **L1 极简** | 改文案/注释、单文件微调、简单问答、轻量单次命令 | `hy4-flash` | `minimal` 或 `low` | `100k` 或 `200k` | `8` |
| **L2 常规** | 单模块功能实现、写/改脚本、补单测、批量改文档、常规 Bug 修复 | 文档/简单脚本用 `hy4-flash`；代码逻辑用 `deepseek-v4.1-flash` | `medium` | `auto`（默认最大） | `20` |
| **L3 复杂** | 跨模块重构、复杂调试排障、多步骤工程实现、高风险改动 | `deepseek-v4.1-flash` | `high`（极难可升至 `xhigh` / `max`） | `auto`（默认最大，必要时 `1m`） | `35` |

- **上下文原则**：默认使用 `--autocompact auto`（跟随模型最大上下文）；仅在 **L1 极简任务** 时按档位收紧至 `100k`–`200k`。
- **过载兜底**：可附加 `--fallback-model hy4-flash`（当主选为 `deepseek-v4.1-flash` 时）。

## 3. 权限策略与特殊需求覆盖

- **默认模式**：允许直接修改文件与执行命令，headless 调用时使用 `-y`（预授权工具执行）。
- **特殊需求覆盖**（根据用户当次说明动态收紧）：
  - **只读调研 / 代码审查**：使用 `--permission-mode plan` 或 `--tools "Read,Glob,Grep"`，不加 `-y`。
  - **只修改文档**：使用 `-y --tools "Read,Edit,Write,Glob,Grep"`，并在 prompt 中明确限定只允许修改目标文档路径、禁止改动代码和运行命令。
  - **只执行脚本 / 命令**：使用 `-y --tools "Bash,Read"`，并在 prompt 中明确限定只运行指定脚本。
  - **隔离修改（高风险改动）**：增加 `-w`（`--worktree`）在独立 git worktree 中执行。
- **默认禁止**：除非用户明确要求，在 prompt 中要求 `codebuddy` **不要执行 `git commit` 或 `git push`**。

## 4. 职能预设与动态临时预设（`--append-system-prompt`）

给子 CLI 追加提示词时，遵循**“极简职能约束 + 硬权限收紧”**原则：**永远使用 `--append-system-prompt` 追加**（绝不用 `--system-prompt` 全覆盖，避免破坏内置工具规范），且**禁止写长篇人设背景**（如“你是20年经验架构师”）。

### 4.1 常用内置职能预设

| 预设 | 适用场景 | 建议权限参数 | `--append-system-prompt` 核心规则 |
| :--- | :--- | :--- | :--- |
| **Implementer（实现者）** | 编写/修改代码、修 Bug、补单测 | `-y` | 最小改动原则；只改目标范围，不顺手重构无关代码；改完跑验证；禁止 `git commit/push`；最后仅输出改动文件清单与验证结果。 |
| **Reviewer（审查者）** | 审查 `git diff`、查漏洞与边界条件 | `--permission-mode plan` 或 `--tools "Read,Glob,Grep,Bash"`（不加 `-y`） | 只读审查，禁止修改文件；重点检查边界条件、空值/异常处理、逻辑漏洞与安全风险；按「严重问题 / 一般问题 / PASS or FAIL」输出结构化报告。 |
| **Explorer（调研者）** | 代码库定位、调用链梳理、日志检索 | `--tools "Read,Glob,Grep"`（不加 `-y`） | 只读调研，禁止修改文件；只返回带文件路径与行号的精简结论，不粘贴大段源码原文。 |
| **Doc / Script Worker** | 纯改文档或纯执行指定脚本 | 改文档：`-y --tools "Read,Edit,Write,Glob,Grep"`；跑脚本：`-y --tools "Bash,Read"` | 严格限定在目标文档路径或指定脚本内操作，不触碰无关代码；输出执行摘要。 |

### 4.2 自主创建临时预设（推荐按需启用）

当任务有明确专项特征、上述 4 个预设不够贴合时（例如：日志根因定位、接口契约核对、性能瓶颈排查、批量格式迁移、单测修复闭环等），**主 Agent 应根据当前任务自主生成一份临时职能预设**，随本次调用通过 `--append-system-prompt` 注入。

临时预设编写规范（严格控制在 3–5 行以内）：
1. **核心职责**：一句话界定本次子智能体唯一要解决的问题。
2. **硬边界**：明确允许和禁止触碰的文件、命令或行为（并同步用 `--tools` / `--permission-mode` 锁定）。
3. **验证动作**：明确完成前必须执行的检查（如跑指定测试、校验语法、对比输出）。
4. **输出协议**：规定返回给主 Agent 的精简格式（避免返回冗长过程日志）。

## 5. 省额度与启动优化

1. **合并任务与会话复用**：
   - 同一模块的多项相关改动尽量合并为一次任务单下发，减少反复冷启动开销。
   - 同一任务的追问、补充修改或报错修复，优先用上次返回的 `session_id` 执行 `codebuddy -r <session_id>` 续聊，以复用上下文缓存。
2. **按需跳过 MCP 加载**：
   - 纯代码、文档、脚本类任务（不需要 MCP 工具时），默认附加 `--strict-mcp-config`，避免加载多余的 MCP 工具定义，降低基础输入 token。
   - 若任务明确需要调用本机 MCP 服务，则移除 `--strict-mcp-config`。

## 6. 执行流程

### Step 1：评估并确认路由
在调用前先确定：目标工作目录、难度档位（L1/L2/L3）、`--model`、`--effort`、`--autocompact`、权限参数，以及选用内置职能预设还是临时构造专属预设。

### Step 2：构造自包含任务单（Prompt）
`codebuddy` 无法读取当前对话上下文，因此传给 `-p` 的指令必须自包含：
1. **明确目标**：要完成什么。
2. **范围与约束**：目标文件/目录、特殊限制（如“只改文档”“不自动 commit”）。
3. **验收标准**：完成后需要输出修改摘要和验证结果。

> **Shell 转义提示**：prompt 或 `--append-system-prompt` 包含换行/引号时，Windows 下优先使用 PowerShell here-string（`@' ... '@`）变量传递，Linux/macOS 下使用单引号 heredoc，避免引号转义出错。

### Step 3：调用 `codebuddy` CLI
- `codebuddy` 需要读取本地配置目录 `~/.codebuddy` 并访问模型网络接口；在沙箱环境中调用时需允许访问本地配置与网络。
- 先切到目标项目目录再调用。

标准调用模板（PowerShell）：

```powershell
Set-Location "<目标项目目录>"
$rolePrompt = @'
职责：按最小改动原则实现目标功能并完成验证。
边界：仅修改任务指定范围，禁止顺手重构无关代码，禁止 git commit/push。
输出：完成后仅汇报改动文件清单、核心变更点与验证命令结果。
'@
$prompt = @'
<自包含任务描述与约束>
'@
$prompt | codebuddy -p `
  --model deepseek-v4.1-flash `
  --fallback-model hy4-flash `
  --effort medium `
  --autocompact auto `
  --max-turns 20 `
  --strict-mcp-config `
  --append-system-prompt $rolePrompt `
  -y `
  --output-format json
```
> 若任务需要调用 MCP 服务，去掉 `--strict-mcp-config`。

### Step 4：解析结果、续聊与独立核验
1. 从返回的 JSON 数组中提取最后一条 `"type": "result"` 对象，检查 `is_error`、`result` 与 `session_id`。
2. 如需在同一上下文继续修正或追问，使用返回的 `session_id` 续聊：
   ```powershell
   codebuddy -r <session_id> -p "<补充要求>" --model <model> --effort <effort> -y --output-format json
   ```
3. 如低档模型未解决问题，升级到更高档模型或更高 `--effort` 重试。
4. **独立核验**：涉及文件修改时，主 Agent 应检查 `git status` / `git diff` 或直接抽查关键改动文件与测试结果，确认无误后再向用户汇报（汇报中附上本次使用的模型、思考档位、职能预设与关键变更）。
