---
name: codebuddy-delegate
description: >-
  Delegate coding, documentation, scripting, or read-only investigation to the
  local CodeBuddy CLI. Use when the user requests CodeBuddy, or when SD or PLE
  selects it to implement, review, or verify a task.
---

# CodeBuddy CLI 任务委派

> Author: [RyseQ1u](https://github.com/RyseQ1u)

## 1. 准备调用

- 确认任务授权、执行目录、角色和验收标准。通过宿主执行工具指定工作目录。首次使用或 CLI 版本变化时，用 `codebuddy --version` 和 `codebuddy --help` 核对本机支持的参数和模型 ID。
- 按 [模型表](references/models.md) 选择可用且能力达标的模型。每次显式传 `--model`。用户指定的模型和档位优先，无法使用时说明具体原因。付费模型或 fallback 须在本次可用预算内。
- 任务单包含目标、精确的目标文件路径（主 Agent 派发前尽量先用 `rg` 预定位并写明目录边界，例如纯前端任务禁止读取后端目录）、工作区约束、定向验收命令或验收条件。跨模块大任务拆分为聚焦单模块/少量文件（约 5~10 个文件以内）的独立任务单，避免单会话连续 `-r` 过多轮次导致上下文膨胀或触发频率限制。用 `--append-system-prompt` 追加简短角色规则。宿主支持结构化参数时优先使用。**长任务单或包含代码片段、引号（如 HTML 属性）、换行的内容，必须写入子 Agent 可读的临时文件**，`-p` 只传简短纯文本路径提示（禁止在 PowerShell 下把带引号的长文本直接内联到 `-p "..."`，以免破坏引号解析吞掉后续 `--model` 等参数）。文件应避免落入项目变更或包含凭据。
- 纯代码和本机验证默认传 `--strict-mcp-config`。需要 MCP 时，优先用 `--strict-mcp-config --mcp-config <file>` 加载任务所需的配置，沿用项目的数据访问规则。
- 数据库查询只加载只读 MCP 服务（只读账号或仅暴露查询工具）。服务名、查询工具名和配置路径不在本 Skill 固定，由调用方从当前上下文已知的数据库配置（用户指定或全局规则/记忆）确定后分别经 CLI 参数（`--mcp-config`、`--tools`）和任务单传入，规则见 [SD 查询模式](../SD/SKILL.md)。配置文件放在项目外的固定路径（如 `~/.codebuddy/mcp-readonly-db.json`），不纳入项目变更；连接凭据只保留在该配置或其引用的环境变量中，禁止写入任务单、`-p` 或 `--append-system-prompt`。结构示例（占位符按实际服务替换）：

```json
{
  "mcpServers": {
    "<db-server>": {
      "command": "<mcp-server-command>",
      "args": ["<args>"],
      "env": { "<CONNECTION_ENV>": "<由本机配置提供，勿提交>" }
    }
  }
}
```

| 难度 | 常见任务 | `--effort` | `--autocompact` | `--max-turns` |
|---|---|---|---|---:|
| L1 | 单处文案、简短查找、单条验证命令 | `low` | `100k` | 8 |
| L2 | 单模块开发、常规修复或评审 | `medium` | `auto` | 20 |
| L3 | 跨模块开发、疑难排障或复杂评审（轻量模型如 `hy4flash-free`/`deepseek-v4.1-flash` 可放宽至 `35~40`） | `high` | `auto` | 35 |

只读查询（数据库查询、文件读取与汇总）默认按 L1/L2，`--max-turns` 取 `8~15`，避免探索发散。

## 2. 角色和权限

| 角色 | 调用约束 |
|---|---|
| Reviewer / Explorer | 显式传 `--tools "Read,Glob,Grep"`（从工具白名单物理锁死只读），headless `-p` 调用时附带 `-y` 以放行只读工具、避免权限拦截导致空返回。需要 MCP 时仅加载有只读能力约束的服务。需要 Git 差异时由主 Agent 提供指定 diff 或其文件路径。 |
| Explorer（数据库） | 传 `--strict-mcp-config --mcp-config <只读DB配置>`，`--tools` 仅含 `Read` 与该服务的查询工具（如 `"Read,mcp__<db-server>__<query-tool>"`），附带 `-y`。**不开放 Bash**，禁止经命令行客户端绕过只读约束。仅允许 `SELECT`、`EXPLAIN` 等只读语句，明细查询必须带 `LIMIT`，敏感字段脱敏，涉及生产库须调用方先经用户确认。 |
| Implementer | 根据授权开放读写及验证所需工具。纯文档编辑优先使用 `--tools "Read,Glob,Grep,Edit,Write"`。实现需运行命令时才开放 Bash。仅在宿主授权且 headless 执行确实需要时使用 `-y`。 |
| Verifier | 只运行任务单里的验证命令。简单补测由主 Agent 直接调用命令即可。如需委派，用独立调用及宿主可表达的命令范围限制。验证可能生成的产物也在任务允许范围内。 |

工具白名单只限定可用工具。文件路径和命令范围以宿主授权及任务单为准。默认禁止子 Agent 提交、推送或修改任务范围外的文件。Windows 环境下 CodeBuddy 内置命令工具为 Bash，任务单与角色约束须明确要求直接使用标准 Bash 命令（如 `rm`、`mv`、`cp`、`find`），**禁止从 Bash 内嵌套启动 `powershell`/`pwsh`**（否则会触发 CodeBuddy 自动安全检查拦截）。此外，在任务单或 `--append-system-prompt` 中应要求：**同一文件多处改动尽量合并编辑**（避免单文件反复小步 `Edit` 消耗请求次数）、**`-p` 模式下禁止使用后台命令执行**、**验证阶段优先跑本任务定向校验命令**（避免上来跑全量单测并排查工作区存量失败）。

## 3. 首次调用和续聊

两者都使用 `-p`，**并将 `--model`、档位、轮次预算、角色约束、工具范围、MCP 配置及 `-y` 等 CLI 参数放在 `-p` 之前**（避免 `-p` 文本异常时吞掉模型参数导致回退到默认免费模型）。显式传模型、档位、轮次预算、角色约束、工具范围以及 MCP 配置。**输出格式默认不传 `--output-format json`**（使用精简文本输出，避免大体积 JSON 被 Codex 等宿主截断丢失末尾结果）；**仅在需要提取 `session_id` 做多轮 `-r` 续聊时**才附带 `--output-format json`。**续聊只增加 `-r <session-id>`，并替换本轮任务单。** 每次按原角色重传权限参数，避免依赖会话默认值。复审沿用 Reviewer，返工沿用 Implementer。角色、工作目录或授权范围发生变化时开新会话。模型升级可以沿用原角色及会话。

以下两个命令展示同一 Reviewer 的首次调用与续聊参数。实际使用时替换模型、任务和会话值。宿主的终端审批规则由宿主配置决定。

```powershell
codebuddy --model deepseek-v4.1-flash --effort medium --autocompact auto --max-turns 20 --tools "Read,Glob,Grep" --strict-mcp-config --append-system-prompt "只读审核。返回任务要求的结论与证据。" -y -p "结合指定文件评审方案，返回审核结论和文件行号。"
codebuddy -r "<session-id>" --model deepseek-v4.1-flash --effort medium --autocompact auto --max-turns 20 --tools "Read,Glob,Grep" --strict-mcp-config --append-system-prompt "只读审核。返回任务要求的结论与证据。" -y -p "对照新版方案复审上轮问题。"
```

数据库 Explorer 示例（任务单落盘后仅传路径）：

```powershell
codebuddy --model deepseek-v4.1-flash --effort low --autocompact 100k --max-turns 12 --tools "Read,mcp__<db-server>__<query-tool>" --strict-mcp-config --mcp-config "<只读DB配置路径>" --append-system-prompt "只读查询。仅执行 SELECT/EXPLAIN，明细带 LIMIT，敏感字段脱敏。返回结论、执行的 SQL 与行数。" -y -p "按任务单 <任务单路径> 执行查询并返回结果。"
```

## 4. 会话目录写入与本地代理被沙箱拦截

1. 错误明确指向 CodeBuddy 会话目录写入或连接本地代理端口（如 `connect EACCES 127.0.0.1:<port>`）被宿主沙箱拦截时，经宿主审批机制申请**仅本条 CodeBuddy 命令**在沙箱外运行。若当前宿主环境已明确默认沙箱会拦截上述通信/写入，可直接按宿主规则申请沙箱外运行，避免先撞错再重试。Codex 用 `sandbox_permissions: "require_escalated"`，审批理由说明此命令需要写会话记录以便续聊（或连接本地代理）。沿用原命令、工作目录和角色权限，审批范围限本次调用。
2. 获批后执行该调用。Reviewer 初审和复审均保留 `--tools "Read,Glob,Grep"` 与 `-y`（只读由工具白名单保证），并沿用原有只读 MCP 限制。后续调用仍按宿主权限执行，遇到同类拦截再按该调用申请。
3. 审批未决时等待。审批被拒或宿主无法发起审批时，暂停工作流，报告受阻阶段及原因。保留已有进度，禁止用不落盘模式、普通重试或切换子 Agent 绕过审批。收到后续授权后从受阻步骤继续。

## 5. 判断结果与恢复

1. 记录进程退出码，分别保留标准输出和错误输出。默认纯文本输出直接读取结论；仅当启用 `--output-format json` 时解析最终结果对象（若当前 CLI 返回 JSON 数组，则从中取最后一个 `type: result`）。没有可识别结果、进程失败或 `is_error: true` 时视为调用异常。进程退出码为零仍须检查结果和任务证据。
2. 评审按调用方给出的结论格式返回。执行和验证任务返回 `DONE`、`NEEDS_CONTEXT` 或 `BLOCKED`。同时提供实际工作目录、改动路径、验证命令和各自结果（通过、失败或未运行），附最短必要证据。只读查询任务返回状态、结论摘要和证据（文件为 `路径:行号`，数据库为实际执行的 SQL 与返回行数），明细最多 20 行。调用成功但证据缺失时，保留验证状态为未确认。
3. `NEEDS_CONTEXT` 时补足必要信息。调用中断（含 `Max turns exceeded`）或 `BLOCKED` 时先检查工作区已产生的改动及验证证据：若**已有部分改动**再决定 `-r <session-id>` 续聊收尾或补测；若**0 改动**且表现为只读探索发散，应直接止损，避免重复消耗轮次。会话 ID 缺失或已失效时，在确认现场后用原角色开新会话，传入剩余任务。遇到 `429` 频率/配额限制时，在重置时间前不再重试同一模型，可在本次授权预算内切换其他 CodeBuddy 模型。**禁止自动调用或回退到宿主本地/内置子 Agent**；任何情况下如需改派宿主本地/内置子 Agent，**必须先向用户说明情况并获得明确确认后**才可调用，未获确认前暂停并等待用户决定。对因模型能力不足而返工的任务按模型表升级。登录、权限、CLI 参数或网络异常按具体原因处理。
4. 主 Agent 依据调用方工作流，以实际目录的改动和验证证据为准。最终说明实际使用的模型、任务状态和未验证事项。
