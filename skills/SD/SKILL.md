---
name: SD
description: >-
  Directly delegate a clear, bounded task to a subagent. Use for /SD, when the
  user asks to hand off a change without a planning or review loop, or when the
  agent needs to query a database through MCP or read, search, or summarize
  local files (logs, configs, data files, large code areas) whose raw output
  would bloat the main context.
---

# SD（Sub Do）快速委派

> Author: [RyseQ1u](https://github.com/RyseQ1u)

适合范围明确的小改动，以及只读的数据库查询、本地文件读取与检索。主 Agent 做轻量工作区检查和验收，子 Agent 自行定位、执行与验证。

## 0. 模式判定

| 模式 | 适用 | 流程 |
|---|---|---|
| 变更模式 | 修改代码、文档、配置 | 第 1~3 节 |
| 查询模式 | 通过 MCP 查询数据库；读取、检索或汇总本地文件、日志、数据 | 第 4 节 |

查询模式仅在委派收益明显时使用：需读取多个或大体积文件、连续多条或探索性查询、原始结果冗长而主 Agent 只需结论。单个小文件或单条简单查询由主 Agent 直接完成。任务同时含查询与修改时按变更模式执行。

## 1. 记录基线并派发

1. 在实际执行目录记录当前 `HEAD`（如有）和 `git status --porcelain=v1 --untracked-files=all`。工作区已有改动时，为现有变更路径记录暂存条目（`git ls-files --stage -- <path>`）和工作区文件哈希（`git hash-object --no-filters -- <path>`）。已有改动很多时优先记录可能重叠的路径。删除的文件记录为缺失。快照留在宿主临时区。
2. 按用户原始要求直接派发给 Implementer。任务单写明目标、精确目标与参考文件路径（主 Agent 先用 `rg` 预定位并写明目录边界）、已有改动保护、禁止顺手修改未指定的文档，以及 1 条定向验证命令（若涉及 Python/Node 脚本，写明项目虚拟环境解释器路径并允许缺包时用标准库替代）。实现任务按 [codebuddy-delegate](../codebuddy-delegate/SKILL.md) 默认不传 `--tools`、给足 `--max-turns`（常规/多文件实现直接给 `50` 轮）。返回实际目录、改动路径、验证命令和结果。默认在该目录执行，本流程也允许用户显式指定隔离目录。
3. 默认使用 [codebuddy-delegate](../codebuddy-delegate/SKILL.md)，按其中规则调用和续聊。**禁止自动调用或回退到宿主本地/内置子 Agent**：仅当用户明确指定，或 CodeBuddy 不可用/受阻且**经用户明确确认后**，才可选用其他可用且具备等效权限的子 Agent，沿用同样的任务单和验收条件，并说明实际使用者；未获确认前应暂停并询问用户。会话写入审批被拒或无法发起时按公共规则暂停，该情形不适用回退或补救。

## 2. 快速验收

1. 在执行目录复查 `HEAD` 和 `git status --porcelain=v1 --untracked-files=all`。把派发前后状态与子 Agent 报告对照，覆盖暂存、未暂存及未跟踪文件。统计量可用 `git diff --stat HEAD` 查看已跟踪的差异。没有初始提交时分别查看 `git diff --stat` 和 `git diff --cached --stat`。
2. 对照已保存的暂存条目和哈希，发现重叠或意外变化时仅核对相关路径。此前已变更且缺少内容基线的路径，按已核查的范围说明归属。文案或纯配置调整可以定向核对。行为改动需有对应验证证据。预期需要改动而状态无变化时，核对目标是否原本已满足。
3. 证据齐全则交付。缺少验证或存在局部缺陷时最多补救一次，优先复用现场与会话，只派发剩余动作。确认影响已扩大到多个模块或需要方案取舍时，报告现有改动和影响范围，建议转入 PLE，按用户授权接续。补救后仍未通过时说明已完成内容和具体阻塞。

## 3. 交付

简述结果、实际使用的子 Agent、可归属的改动，以及验证命令和结果。存在归属未确认、未运行或失败的验证时，明确指出。

## 4. 查询模式

1. **派发前**：在执行目录记录 `git status --porcelain=v1 --untracked-files=all`，用于事后确认无写入，无需哈希快照。任务单写明：待回答的问题（**单次只限定 `1~2` 个明确问题**，跨多链路大问题拆分派发）、数据源（本地文件须由主 Agent 先用 `rg` 给出文件路径与行号范围，写明**“不得扩展到所列目录/文件以外”**；数据库写明 MCP 服务名与库/表范围）、禁止访问的范围、并行与收尾条款（**多个 `Read`/`Grep` 同轮并行发出；工具调用累计约 15 次、L3 跨链路分析约 25 次，或读完所列数据源后立即停止探索并输出报告，未查到的项标为未确认，禁止继续搜索**）、返回格式。任务单不得包含凭据。
2. **确定数据库连接参数**：本 Skill 不固定 MCP 服务名、查询工具名和配置路径，主 Agent 直接使用当前上下文中已知的数据库配置（用户在本次请求中指定的，或宿主已加载的全局规则/记忆中的配置），用于组装子 Agent 调用参数（`--mcp-config`、`--tools`），并将目标库/表范围与环境写入任务单。存在多个候选库时先按用户指定的库名或环境选择，仍不明确则询问用户。上下文中没有可用配置时暂停并询问用户，禁止猜测，并建议用户将配置固化为全局规则或记忆（如 `/learn`）。凭据只保留在 MCP 配置文件中，禁止写入任务单、规则或记忆。
3. **子 Agent 与权限**：按 [codebuddy-delegate](../codebuddy-delegate/SKILL.md) 以 Explorer 角色派发。单一问题定向查库/读少量已知文件给 `--max-turns 15~25`；**跨链路只读分析给 `--max-turns 35`**。读文件传 `--tools "Read,Glob,Grep"`；查数据库传 `--tools "Read,ToolSearch,DeferExecuteTool"` 与任务指定的只读 `--mcp-config`，不开放 Bash。回退规则与第 1 节相同：**禁止自动调用或回退到宿主本地/内置子 Agent**，CodeBuddy 不可用或受阻时先向用户说明并获得明确确认。
4. **数据库规则**：只经指定的只读 MCP 服务查询；仅允许 `SELECT`、`EXPLAIN` 等只读语句，禁止 DDL/DML；查询必须带 `LIMIT`（聚合统计除外）；涉及生产库须先经用户确认；敏感字段（手机号、证件号、密钥等）脱敏返回。
5. **返回格式**：状态 `DONE`、`NEEDS_CONTEXT` 或 `BLOCKED`；结论摘要；证据（文件为 `路径:行号`，数据库为实际执行的 SQL 与返回行数）；明细最多 20 行，其余给统计。
6. **验收**：若首次调用触发 `Max turns exceeded` 被截断无报告，**不要直接放弃已读上下文**，先按 [codebuddy-delegate](../codebuddy-delegate/SKILL.md) 第 5.3 节取最新 `.jsonl` 会话 ID，用 `-r <session-id> --max-turns 3 --tools "Read"` 续聊收尾一次提取报告。随后复查 `git status` 确认与派发前一致，并由主 Agent 抽查 1~2 处关键证据（回读引用行，或经同一 MCP 重跑一条低成本查询，如 `count`）。证据缺失或抽查不符时最多补救一次，仍不符则标为未确认。
7. **交付**：给出结论、证据、执行过的查询及实际使用的子 Agent 和模型，不贴大段原始数据。存在未确认结论时明确指出。
