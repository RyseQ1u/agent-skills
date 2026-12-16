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

- 确认任务授权、执行目录、角色和验收标准。通过宿主执行工具指定工作目录；含中文、空格或引号的路径先确认实际路径再传参。命令示例标明适用 Shell（Bash 或 Windows PowerShell），按宿主实际可用工具选用，不跨 Shell 嵌套。首次使用或 CLI 版本变化时，用 `codebuddy --version` 和 `codebuddy --help` 核对本机支持的参数和模型 ID，并把核对日期记入模型表或交付记录。
- 按 [模型表](references/models.md) 选择可用且能力达标的模型。每次显式传 `--model`。用户指定的模型和档位优先，无法使用时说明具体原因。付费模型或 fallback 须在本次可用预算内。
- 任务单包含目标、精确的目标与参考文件路径（主 Agent 派发前先用 `rg` 预定位路径与行号范围并写明目录边界，避免子 Agent 长时间摸底）、工作区约束（**禁止顺手修改任务单未指定的文档或无关文件**）、定向验收命令。若涉及运行 Python/Node 等脚本，写明项目虚拟环境解释器路径（如 `.venv/Scripts/python.exe`），读取 `.xlsx` 等格式缺第三方库时优先用标准库（如 `zipfile` + `xml.etree.ElementTree`），禁止擅自安装依赖。**只读分析/查询任务单单次只聚焦 `1~2` 个明确问题**，写明“不得扩展到所列目录/文件以外”，并附收尾条款：“工具调用累计约 15 次（复杂只读约 25 次）或读完所列文件后，立即停止探索并按格式输出报告；未查到的项标为未确认。”用 `--append-system-prompt` 追加简短角色规则。**长任务单或包含代码片段、引号、换行的内容，必须写入临时文件**，`-p` 只传简短纯文本路径提示（避免 PowerShell 引号解析吞掉后续 `--model` 等参数）。文件应避免落入项目变更或包含凭据。
- 纯代码和本机验证默认传 `--strict-mcp-config`。需要 MCP 时，优先用 `--strict-mcp-config --mcp-config <file>` 加载任务所需的配置，沿用项目的数据访问规则。`--strict-mcp-config` 把 MCP 来源限定为本次 `--mcp-config` 指定的配置，`--mcp-config` 才是指向配置文件本身的参数。只加载已核实由服务能力或账号权限保障只读的服务；无法确认只读则不派发。
- 数据库查询只加载只读 MCP 服务（只读账号或仅暴露查询工具）。服务名、查询工具名和配置路径不在本 Skill 固定，由调用方从当前上下文已知的数据库配置（用户指定或全局规则/记忆）确定后分别经 CLI 参数（`--mcp-config`、`--tools`）和任务单传入。**查询规范以 [SD 查询模式](../SD/SKILL.md) 第 4 节为准**：先确认项目、环境和 SQL 方言，再发现表、检查字段与关系，按需检查索引及安全只读计划；方言未确认不得猜测，明细 MySQL 用 `LIMIT`、Oracle 11g 用 `ROWNUM`。配置文件放在项目外的固定路径（以 `<只读DB配置路径>` 占位），不纳入项目变更；连接凭据只保留在该配置或其引用的环境变量中，禁止写入任务单、`-p` 或 `--append-system-prompt`。结构示例（占位符按实际服务替换）：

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

| 场景 | `--effort` | `--autocompact` | `--max-turns` |
|---|---|---|---:|
| 定向只读查询（单一问题查库/读少量已知文件）、单处小改动 | `low` | `100k` | 15~25 |
| 跨链路只读分析、复杂评审 | `high` | `auto` | 35 |
| 常规及多文件实现加验证（不再抠轮次，避免临门截断） | `medium` / `high` | `auto` | 50 |

**参数语义区分**：`--effort` 控制推理强度，`--autocompact` 控制自动压缩窗口，`--max-turns` 限制模型回合数，**都不等同于上下文窗口大小**。默认沿用模型自动窗口，**不强制传 `--context-window`，也不强制 `--max`**。仅在需求明确、本机 CLI 能力支持且预算允许时才显式传 `--context-window`；续聊保持与主会话相同的模型与窗口策略。窗口不足时优先缩小读取范围（见第 1 节任务单与 SD 分窗），超轮次沿用 P0 的收尾机制，不借扩窗掩盖发散；原有轮次与费用策略不变。

## 2. 角色和权限

| 角色 | 调用约束 |
|---|---|
| Reviewer / 文件 Explorer | 显式传 `--tools "Read,Glob,Grep"`（只限制内置工具），默认叠加 `--strict-mcp-config`（只限制 MCP 配置来源，不加载外部 MCP 配置）。本地文件只读由上述内置工具约束支撑；`-y` 只跳过常规询问，`--allowedTools` 只添加预授权，二者**均不能独立保证只读**，也不替代宿主授权与任务单边界。需要 Git 差异时一律由主 Agent 提供指定 diff 或其文件路径，不委派子 Agent 自行取 diff。 |
| Explorer（数据库） | 传 `--strict-mcp-config --mcp-config <只读DB配置>`，**`--tools "Read,ToolSearch,DeferExecuteTool"`**，**不开放 Shell/Bash**。注意：`--tools` 仅限定内置工具，CodeBuddy 通过 `ToolSearch` 和 `DeferExecuteTool` 延迟加载 MCP 工具，**禁止把 `mcp__...` 写进 `--tools` 而裁掉这两个内置工具**；如需预授权单个 MCP 工具可用 `--allowedTools "Read,ToolSearch,DeferExecuteTool,mcp__<db-server>__<query-tool>"`，需要显式拒绝时用 `--disallowedTools`。仅加载已核实只读（由服务能力或账号权限保障）的指定配置，无法确认则不派发；查询规范见 [SD 查询模式](../SD/SKILL.md) 第 4 节。 |
| Implementer | **默认不传 `--tools`**（使用完整内置工具，避免误伤内部能力）。纯文档编辑才可收紧为 `--tools "Read,Glob,Grep,Edit,Write"`。仅在宿主授权且 headless 执行确实需要时使用 `-y`。 |
| Verifier | 只运行任务单里的验证命令。简单补测由主 Agent 直接调用命令即可。如需委派，用独立调用及宿主可表达的命令范围限制。验证可能生成的产物也在任务允许范围内。 |

权限参数含义须区分：`--tools` 只限定**内置工具**白名单；`--allowedTools` 在默认可用集合上**添加预授权**（含已授权的 MCP 工具，不等于收窄工具范围）；`--disallowedTools` **显式拒绝**指定工具；`--strict-mcp-config` 限定 MCP 来源仅为本次配置；`--mcp-config` 指定配置文件。`-y` 跳过常规询问，不代表只读或免审批；宿主处于 `dontAsk` 策略时，仍需询问的动作应直接拒绝，本轮不切换默认策略。复审、续聊及沙箱外调用一律沿用同角色边界，不因已有会话放宽工具或 MCP 范围；沙箱外运行仅按宿主审批放行单条命令，不扩大工具权限。

**定向预授权候选（仅验证，未获批不启用）**：针对文件 Reviewer/Explorer，候选参数为 `--tools "Read,Glob,Grep" --strict-mcp-config --allowedTools "Read,Glob,Grep" --permission-mode dontAsk`，**不叠加 `-y`**。启用前须核对本机帮助与参数解析（长短选项、互斥项、`dontAsk` 模式说明），并在隔离临时样本上实测：可读取无敏感临时文件、不能修改、不能使用 Shell、无额外 MCP；恢复环境后重复核对。只有获得明确授权且集成实测成功，才可考虑替换默认策略；在此之前一律维持本节现有默认权限策略。文件路径和命令范围以宿主授权及任务单为准。默认禁止子 Agent 提交、推送或修改任务范围外的文件。命令按**实际可用工具**选择原生 Bash 或 Windows PowerShell：示例须标明适用 Shell，不得在该 Shell 内嵌套启动另一种 Shell（禁止从 Bash 内启动 `powershell`/`pwsh`，也禁止从 PowerShell 内启动 `bash`/`sh`），**跨 Shell 的删除与移动一律禁止**。含中文、空格或引号的路径按所选 Shell 正确引用（PowerShell 用 `-LiteralPath` 或单引号，Bash 用双引号），先小范围只读确认路径再操作。只读角色不因此新增命令工具，任务单仍须落盘、`-p` 仍最后只传简短路径提示。此外，`--max-turns` 按**模型回合数**计算，任务单或 `--append-system-prompt` 应要求：多个独立的 `Read`/`Grep`/`Glob` 同轮并行发出；同一文件改动合并完成（大改直接 `Write` 整体覆写）；批量命令合并执行；`-p` 模式下禁止后台命令；写完目标文件后**只跑任务单指定的定向验证命令即输出报告**，不做额外多轮自检。

## 3. 首次调用和续聊

两者都使用 `-p`，**并将 `--model`、档位、轮次预算、角色约束、工具范围、MCP 配置及 `-y` 等 CLI 参数放在 `-p` 之前**（避免 `-p` 文本异常时吞掉模型参数导致回退到默认免费模型）。显式传模型、档位、轮次预算、角色约束、工具范围以及 MCP 配置。**主 Agent 首次派发前先用 `[guid]::NewGuid().ToString()` 或等价方式生成 UUID**，把任务、角色、实际执行目录、权限范围和该 ID 记入本次任务记录（SD 复用宿主任务记录，PLE 写入检查点）。**首次命令传 `--session-id "<UUID>"`，续聊只用 `-r "<原UUID>"`；两者互斥，不得同时出现。** 续聊时替换本轮任务单，并按原角色重传权限参数，避免依赖会话默认值。复审沿用对应 Reviewer 的 ID、返工沿用对应 Implementer 的 ID，重新传权限参数；只读收尾可进一步收紧工具范围。各独立任务、角色、执行目录或授权范围变化时新建会话并生成新 UUID，模型升级可沿用原角色及会话。**输出格式默认不传 `--output-format json`**（使用精简文本输出，避免大体积 JSON 被 Codex 等宿主截断丢失末尾结果）；仅在需要直接从 stdout 解析 `session_id` 时才附带 `--output-format json`。**成本统计按需启用**：默认保持纯文本，只有用户明确要求成本报告时才启用本机支持的 `--output-format stream-json`，并按本机 `--help` 核对 `--verbose` 等前置要求；仅解析最终 `result._meta["codebuddy.ai/sessionCost"]` **已返回**的模型、积分、Token、会话范围字段，缺失标未知，不推算价格。stdout 与 stderr 分开处理，长日志不进入主上下文、仓库或检查点，读取失败不重跑模型；成本采集失败与业务结果失败分别记录。**禁止按会话目录 `.jsonl` 的最近修改时间猜 ID**（见第 5 节）。

以下两个命令展示同一 Reviewer 的首次调用与续聊参数。实际使用时替换模型、任务和会话值。宿主的终端审批规则由宿主配置决定。

```powershell
codebuddy --session-id "<Reviewer UUID>" --model deepseek-v4.1-flash --effort medium --autocompact auto --max-turns 20 --tools "Read,Glob,Grep" --strict-mcp-config --append-system-prompt "只读审核。Git 差异由主 Agent 提供。多个 Read/Grep 同轮并行发出，读完指定范围或达到工具调用上限立即输出结论与证据。" -y -p "结合指定文件评审方案，返回审核结论和文件行号。"
codebuddy -r "<Reviewer UUID>" --model deepseek-v4.1-flash --effort medium --autocompact auto --max-turns 20 --tools "Read,Glob,Grep" --strict-mcp-config --append-system-prompt "只读审核。Git 差异由主 Agent 提供。返回任务要求的结论与证据。" -y -p "对照新版方案复审上轮问题。"
```

数据库 Explorer 首次调用示例（派发前生成 Explorer UUID，任务单落盘后仅传路径）：

```powershell
codebuddy --session-id "<Explorer UUID>" --model deepseek-v4.1-flash --effort low --autocompact 100k --max-turns 15 --tools "Read,ToolSearch,DeferExecuteTool" --strict-mcp-config --mcp-config "<只读DB配置路径>" --append-system-prompt "只读查询。先确认项目、环境与方言，未确认方言不得猜列；仅执行 SELECT/EXPLAIN 及环境许可的安全只读计划分析，明细 MySQL 用 LIMIT、Oracle 11g 用 ROWNUM，聚合按需处理，敏感字段脱敏。返回结论、执行的 SQL 与行数。" -y -p "按任务单 <任务单路径> 执行查询并返回结果。"
```

同一 Explorer 续聊示例（沿用原 ID，重传权限并替换任务单）：

```powershell
codebuddy -r "<Explorer UUID>" --model deepseek-v4.1-flash --effort low --autocompact 100k --max-turns 15 --tools "Read,ToolSearch,DeferExecuteTool" --strict-mcp-config --mcp-config "<只读DB配置路径>" --append-system-prompt "只读查询。沿用已确认的方言与查询规范，敏感字段脱敏。返回结论、执行的 SQL 与行数。" -y -p "按续聊任务单 <任务单路径> 继续查询并返回结果。"
```

示例中的 `-y` 仅在宿主授权范围内使用；`--tools` 只限制内置工具，`--strict-mcp-config` 只限制 MCP 配置来源，`-y` 与 `--allowedTools` 均不能独立保证只读；数据库查询的实际只读还依赖已核实的服务能力或数据库账户权限，无法确认数据库只读时不得派发。

**无工具收尾候选项（未实测通过前不替换现有策略）**：本机帮助说明 `--tools ""` 表示禁用全部内置工具，但必须分别在 Windows PowerShell 5.1 与 pwsh 下，用**无模型参数回显样本**确认空字符串作为独立参数传入并记录实际启动器；回显只能证明参数未被吞掉，不能替代真实 CLI 行为验证。集成用例：同一会话 `-r` 续聊、`--max-turns 3`、`--strict-mcp-config`、仅引用已读内容输出且全程无新增工具调用。若空串丢失、启动器行为不明或集成未验证，维持 P0 的 `--tools "Read"` 收尾，**不得把空串误传为默认全工具**。只读任务触发 `Max turns exceeded` 后的现行收尾示例（使用派发前记录的原 ID，切断搜索/查库工具，仅收尾输出报告）：

```powershell
codebuddy -r "<原UUID>" --model deepseek-v4.1-flash --effort low --autocompact auto --max-turns 3 --tools "Read" --strict-mcp-config --append-system-prompt "只读收尾。禁止继续探索。" -y -p "停止探索，不再读取新业务文件；仅根据已读内容按任务单格式输出报告，未确认项标为未确认。"
```

## 4. 会话目录写入与本地代理被沙箱拦截

1. 错误明确指向 CodeBuddy 会话目录写入或连接本地代理端口（如 `connect EACCES 127.0.0.1:<port>`）被宿主沙箱拦截时，经宿主审批机制申请**仅本条 CodeBuddy 命令**在沙箱外运行。若当前宿主环境已明确默认沙箱会拦截上述通信/写入，可直接按宿主规则申请沙箱外运行，避免先撞错再重试。Codex 用 `sandbox_permissions: "require_escalated"`，审批理由说明此命令需要写会话记录以便续聊（或连接本地代理）。沿用原命令、工作目录和角色权限，审批范围限本次调用。
2. 获批后执行该调用。Reviewer 初审和复审均沿用同一 Reviewer ID（复审用 `-r`，重传权限参数），保留 `--tools "Read,Glob,Grep"`（限制内置工具）与默认 `--strict-mcp-config`（限制 MCP 配置来源）；`-y` 仅跳过常规询问、`--allowedTools` 仅添加预授权，二者都不独立保证只读，数据库只读仍依赖已核实的服务能力或账户权限，无法确认则不派发。其余沿用原有只读 MCP 限制与“Git 差异由主 Agent 提供”的边界。后续调用仍按宿主权限执行，遇到同类拦截再按该调用申请。
3. 审批未决时等待。审批被拒或宿主无法发起审批时，暂停工作流，报告受阻阶段及原因。保留已有进度，禁止用不落盘模式、普通重试或切换子 Agent 绕过审批。收到后续授权后从受阻步骤继续。

## 5. 判断结果与恢复

1. 记录进程退出码，分别保留标准输出和错误输出。默认纯文本输出直接读取结论；仅当启用 `--output-format json` 时解析最终结果对象（若当前 CLI 返回 JSON 数组，则从中取最后一个 `type: result`）。没有可识别结果、进程失败或 `is_error: true` 时视为调用异常。进程退出码为零仍须检查结果和任务证据。
2. 评审按调用方给出的结论格式返回。执行和验证任务返回 `DONE`、`NEEDS_CONTEXT` 或 `BLOCKED`。同时提供实际工作目录、改动路径、验证命令和各自结果（通过、失败或未运行），附最短必要证据。只读查询任务返回状态、结论摘要和证据（文件为 `路径:行号`，数据库为实际执行的 SQL 与返回行数），明细最多 20 行。调用成功但证据缺失时，保留验证状态为未确认。
3. `NEEDS_CONTEXT` 时补足必要信息。恢复前先按**实际可见错误**分类，不凭猜测扩展：重复思考但无正文、模型或子 Agent 不可用、MCP 慢启动或连接失败、限额/配额（`429`）、进程异常退出、已完成但截断无报告。先确认旧进程是否仍在运行，再核对工作区实际改动与已回收证据，决定收尾、续聊或仅补剩余项；任何情况下无输出不得判为成功。配额重置时间只采用 CLI 返回值或宿主记录中**实际给出**的值，共享配额按实际范围处理，不假定 `-p` 一定返回 ACP 字段。SD 补救上限、PLE 原轮次预算与“禁止擅自改派执行方”保持不变。调用中断（含 `Max turns (N) exceeded`）或 `BLOCKED` 时再按角色分流恢复：
   - **只读任务（Reviewer / Explorer）触发 `Max turns exceeded`**：因 CLI 触达上限直接截断且不输出报告，**禁止按“0 改动”直接止损丢弃已读成果**。优先使用派发前记录的会话 ID；只有旧任务未记录 ID 时，才核对 CLI 返回值或宿主历史记录，且该 ID 必须唯一对应本任务、角色和目录。**禁止按会话目录 `.jsonl` 的最近修改时间猜 ID**，ID 冲突、失效、缺失或归属不明时先确认旧调用已退出并核对实际差异与证据，不能归属则按原角色新建会话只做剩余工作，禁止重复已完成动作。ID 可用时用 `-r "<原UUID>" --max-turns 3 --tools "Read" --strict-mcp-config`（切断 `Grep`/`Glob`/MCP 继续搜索能力）**续聊收尾一次**，提示词改为：`"停止探索，只根据已读内容按任务单格式输出报告；未查到的项标为未确认。"` 若无法恢复或收尾后仍无有效结论，止损并将缺失项标为未确认。
   - **实现任务（Implementer）中断或超限**：先检查工作区实际 diff 与验证证据；若**已有部分改动**，用 `-r "<原UUID>"` 续聊补完剩余改动与定向验证；仅当实现任务跑满轮次仍 **0 改动**（纯探索发散未落盘）时才直接止损，由主 Agent 预定位精确文件并拆小范围后重派。
   - **缺少依赖或解释器错误（如 Python `ModuleNotFoundError`）**：不要直接中断放弃；先检查项目内是否存在带依赖的虚拟环境（如 `.venv/Scripts/python.exe`）或可改用标准库替代方案（如 `zipfile` + `xml.etree.ElementTree` 读 `.xlsx`），用 `-r "<原UUID>"` 续聊告知正确解释器或无依赖方案。仅当确需安装新包（变更本机/项目环境）时才暂停请用户确认。
   - 会话 ID 冲突、失效、缺失或归属不明时，先确认旧调用已退出，核对实际差异和证据，再用原角色开新会话只传入剩余任务，禁止重复已完成动作；不得绕过审批或改用未授权的执行方。遇到 `429` 频率/配额限制时，在重置时间前不再重试同一模型，可在本次授权预算内切换其他 CodeBuddy 模型。**禁止自动调用或回退到宿主本地/内置子 Agent**；任何情况下如需改派宿主本地/内置子 Agent，**必须先向用户说明情况并获得明确确认后**才可调用，未获确认前暂停并等待用户决定。对因模型能力不足而返工的任务按模型表升级。登录、权限、CLI 参数或网络异常按具体原因处理。
4. 主 Agent 依据调用方工作流，以实际目录的改动和验证证据为准。最终说明实际使用的模型、任务状态和未验证事项。
