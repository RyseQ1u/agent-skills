# 更新日志

本项目的所有重要变更均记录于此。

## [未发布]

### 新增
- 将原 `PV` 拆分为两个单一职责 Skill，彻底消除“只出计划”与“直接执行/验收”的触发歧义：
  - `PP`（Plan & Prompt，`skills/PP/SKILL.md`）：严格只读规划，仅落盘自包含 `plan.md` 并输出给交互式 CodeBuddy 的启动指令，严禁修改任何业务仓库文件或调用 `codebuddy -p`。
  - `VR`（Verify & Rework，`skills/VR/SKILL.md`）：与 `PP` 配套的独立验收 Skill，对照 `plan.md` 与基线核对 diff、运行定向验证，有缺陷时输出精简返工提示词。
- 新增 `PLE`（Plan → Review → Execute）全自动多智能体协作开发 Skill（`skills/PLE/SKILL.md`），支持 `/PLE` 直接触发：主 Agent 出方案 → 子智能体只读盲审与修订循环（最多 2 轮）→ 子智能体执行 → 主 Agent 独立验收与返工闭环（最多 2 轮）→ 汇总交付报告。
- 新增 `SD`（Sub Do）极速直通委派 Skill（`skills/SD/SKILL.md`），支持 `/SD` 直接触发：不做 PLE 式方案审核循环，但主 Agent 先用 `rg` 预定位目标/参考路径与行号边界并写明目录范围，再按基线快照与索引条目/工作区指纹核对可归属改动，落地内容仍需相应验证证据。严禁仅以 `git status` + `git diff --stat` 宣称验收通过或“无任何写入”。
- 新增统一模型性能与消耗参考表（`skills/codebuddy-delegate/references/models.md`），集中维护模型状态、成本/限时免费有效期、能力评级与失败升级链路，并内置智能选型决策规则。

### 变更
- **计划归档与结果回写**：`PP` / `VR` / `PLE` 产物改为默认按时间归档在当前项目根目录 `.agent-plans/`（`pp/`、`ple/` 下 `YYYY-MM-DD_HHmm_<slug>` 目录），通过 `git rev-parse --git-path info/exclude` 幂等写入 `.agent-plans/` 实现本地隔离（不改 `.gitignore`），支持外部路径覆盖、项目内不可写回退及旧版项目外路径兼容；`PP` 预建 `result.md` 模板，执行方按轮次回写改动、验证结果、偏离与待确认项，`VR` 自动定位最新运行目录并读取 `result.md`，独立验收后落盘 `verify.md` 并逐条核查待确认项。
- **记录状态说明**：本节为未发布整理稿。历史条目中提及的限时免费期限、`-p` 参数顺序、`30~35`/`50` 轮预算、按 `.jsonl` 最近修改时间恢复等，均为当时版本的描述；现行规则以各 Skill 正文为准（默认 `--output-format text`、所有 CLI 选项在 `-p` 之前、按派发前记录的会话 ID 恢复），旧版本章节原样保留，不改写历史。`SD` 的基线核对采用范围相关路径的状态 + 索引条目/工作区指纹，禁止仅凭 `git status` 判定无写入；成本统计默认关闭、按需启用，缺失字段标未知且不因采集失败重跑模型。未在本轮实测的功能（如 `dontAsk` 预授权切换、无工具收尾）保持未验证状态，不宣称通过。
- **`codebuddy-delegate` / `SD`**：大幅精简自动委派规则并修复实测问题：
  - 放宽实现轮次：常规及多文件实现直接给 `--max-turns 50`，不再按 L1/L2/L3 抠轮次；Implementer 默认不传 `--tools`（使用完整内置工具），避免误伤内部能力。
  - 修复临时 MCP 工具加载：数据库 Explorer 的 `--tools` 改为 `"Read,ToolSearch,DeferExecuteTool"`（适配 CodeBuddy CLI 延迟加载 MCP 机制，不再因把 `mcp__...` 写入 `--tools` 而裁掉 `ToolSearch`/`DeferExecuteTool`）。
  - 补充防摸底发散与脚本缺包兜底：任务单写明参考文件精确路径、禁止顺手改未指定文档、脚本任务注明项目虚拟环境解释器与标准库兜底（如缺 `openpyxl` 用 `zipfile + xml.etree.ElementTree`），遇 `ModuleNotFoundError` 优先 `-r` 续聊切环境而非直接中断。
- **`codebuddy-delegate` / `SD`**：针对 `Max turns (N) exceeded` 截断无报告问题优化委派与恢复规范：
  - 任务单层面：只读任务限定 `1~2` 个问题与 `rg` 预定位目录/行号边界（禁止越界扩展），新增按工具调用次数触发的收尾条款（常规查询约 `15` 次、L3 跨链路分析约 `25` 次或读完所列文件即输出报告），要求多个 `Read`/`Grep` 同轮并行、同文件修改合并或大改整体 `Write`、批量命令合并且验证仅跑一条定向命令。
  - 参数层面：明确 `--max-turns 8~15` 仅适用于单一问题定向查询；跨链路只读分析与多文件实现加验证直接按 L3 给 `30~35` 轮（该分段为历史记录，现行预算见各 Skill 正文的 15~25/35/50）。
  - 恢复层面：说明 `~/.codebuddy/projects/<编码项目目录>/<session-id>.jsonl` 文件名即为会话 ID（无需强依赖 `--output-format json`）；只读任务超限时禁止按“0 改动”止损，改用 `-r <id> --max-turns 3 --tools "Read"` 续聊收尾一次输出报告，实现任务超限继续按 diff 决定续聊或止损。现行规则改为**优先使用派发前记录的 ID**，禁止按 `.jsonl` 最近修改时间猜 ID。
- **`SD`**：新增查询模式，支持经只读 MCP 查询数据库及读取、汇总本地文件；子 Agent 返回结论与证据（SQL/行数、`路径:行号`），主 Agent 通过 `git status` 确认无写入并抽查证据。回退规则不变，改派宿主内置子 Agent 前须经用户确认。数据库连接参数不固定，由主 Agent 从当前上下文（用户指定或全局规则/记忆）取得，缺失时询问用户。
- **`codebuddy-delegate`**：新增数据库 Explorer 角色（仅加载只读 MCP、不开放 Bash）、只读 MCP 配置示例与调用示例，以及只读查询的轮次预算和返回格式。
- **`codebuddy-delegate`**：
  - 将模型白名单解耦至 `references/models.md`。历史条目曾记默认首选 `hy4-flash`（限时免费至 `2026-11-30`），该期限已过，不再作为现行默认依据；现行默认首选 `deepseek-v4.1-flash`，免费备选 `hy4flash-free` 的可用性按账户核对，并要求每次调用显式传入 `--model`。
  - 优化 CLI 调用模板为**单条直调形态**（移除前置 `Set-Location`、`$变量` 展开与管道 `|`，超长方案先落盘再读取），以支持终端 **始终允许（Always Allow）** 按前缀记住、避免反复弹窗确认。现行规则：默认纯文本输出，**所有 CLI 选项（含 `--model`、档位、轮次与权限）都放在 `-p` 之前**，`-p` 之后只放简短任务单路径提示；历史条目中“直接以 `codebuddy -p` 开头”的表述已过时，仅作版本记录保留。
- **`PLE`**：
  - Phase 2/3/4 对接 `codebuddy-delegate` 与 `references/models.md` 动态选型。
  - Phase 4 验收阶段优化为省 Token 补测/补全策略：漏跑验证命令或遗漏修改点优先委派子智能体补全/补跑。
- **`README.md`**：更新收录列表、全量安装命令及各 Skill 自定义说明。

## [0.1.0] - 初始版本

### 新增
- 初始化 `agent-skills` 仓库与 `codebuddy-delegate` Skill（支持难度分级路由、权限策略、内置/临时职能预设与省额度优化）。
