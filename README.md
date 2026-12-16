# agent-skills

由 **RyseQ1u** 维护的 Agent Skills 合集，用于通过子 Agent 交付代码、文档和其他项目任务。支持在 Antigravity 等可加载 `SKILL.md` 的宿主中使用。

## 快速开始

### Antigravity（斜杠命令）

| 需求 | 对话示例 |
| --- | --- |
| 高级 Agent 只读出计划，交给交互式 CodeBuddy 执行 | `/PP 实现财务科目编码配置接口`（落盘到 `.agent-plans/pp/<时间>_<任务>/`，含只读 `plan.md`、`result.md` 回写模板与启动指令，不改代码） |
| 交互式 CodeBuddy 执行完成后，回到高级 Agent 独立验收 | `/VR` 或 `/VR <run-dir 或 plan.md 路径>`（自动定位最新计划并读取 `result.md` 与待确认项，核对 diff、跑验证，输出 `verify.md`，有缺口则出返工提示） |
| 小改动，直接派发并自测 | `/SD 修复清空筛选后页码未重置的问题，并跑相关测试` |
| 只读查库或读大量本地文件，只要结论 | `/SD 通过数据库 MCP 统计近 7 天各状态订单数，返回 SQL 与结果` |
| 跨模块改动，需要先审方案再实施 | `/PLE 修改项目列表的筛选接口，先审方案，再执行并独立验收` |
| 指定 CodeBuddy 做一项任务 | `用 CodeBuddy 只读排查这段日志，返回原因和代码位置` |
| 继续未完成的 PLE | `继续 PLE，检查点是 <checkpoint.md 的绝对路径>` |

### Codex CLI（`$技能名` 调用或 `/skills` 查看）

| 需求 | 对话示例 |
| --- | --- |
| 直接委派小改动 | `$SD 修复清空筛选后页码未重置的问题，并跑相关测试` |
| 完整规划、审核、执行与验收 | `$PLE 修改项目列表的筛选接口，先审方案，再执行并独立验收` |
| 只出计划 | `$PP 实现财务科目编码配置接口`（落盘到 `.agent-plans/pp/<时间>_<任务>/`，含只读 `plan.md` 与 `result.md` 回写模板） |
| 执行后独立验收 | `$VR` 或 `$VR <run-dir 或 plan.md 路径>`（自动定位最新计划并读取 `result.md` 与待确认项，输出 `verify.md`） |
| 实际 CLI 委派规则 | `$codebuddy-delegate 用 CodeBuddy 只读排查这段日志，返回原因和代码位置` |
| 查看当前可用技能 | `/skills` |

**版本注意**：Codex CLI 0.176.0 起默认省略初始技能描述（`omit_skill_descriptions`），`$SD`、`$PLE`、`$PP`、`$VR`、`$codebuddy-delegate` 这类缩写可能影响自然匹配；若未触发，先用 `/skills` 确认技能已加载，或用完整技能名/AGENTS.md 路由显式指定。

如果宿主没有注册原生斜杠命令，可直接用自然语言要求“按 SD 直接委派”或“按 PLE 审核方案并执行”。普通代码分析可以直接描述问题，需要 CodeBuddy 委派时再明确指定。

### 兼容性检查（只读）

`scripts/check-codebuddy.ps1` 只读取本机 `codebuddy --version`、`--help`、仓库示例与模型表，不执行示例、不安装依赖、不连接数据库：

```powershell
powershell.exe -NoProfile -File .\scripts\check-codebuddy.ps1 -SelfTest
pwsh -NoProfile -File ./scripts/check-codebuddy.ps1
pwsh -NoProfile -File ./scripts/check-codebuddy.ps1 -HelpFile <帮助样本> -VersionFile <版本样本>
```

退出码：`0` 必需项通过（可选项缺失仅警告），`1` 明确不兼容，`2` 检查无法完成（帮助或版本为空/格式非法、CLI 失败、样本读取失败）。`-HelpFile` 与 `-VersionFile` 必须成对提供，离线样本模式不启动 CLI；`-SelfTest` 在内存中覆盖正常、缺必需项、缺可选项及目标警告、模型不在明确列表、帮助无模型清单、`--tools-extra` 误当 `--tools`、仅说明文字引用 `--mcp-config`、Reviewer 开放 `Bash,Write` 且无严格 MCP 隔离、同时或完全缺少会话参数、版本为空/非法/含敏感文本、CLI 失败。错误输出已脱敏，不回显异常样本、凭据或完整堆栈；未知权限与价格只标未知，不误报不兼容。

### 成本统计（按需）

默认保持 `--output-format text` 纯文本；仅在用户明确要求成本统计时，才按 [codebuddy-delegate](./skills/codebuddy-delegate/SKILL.md) 启用受支持的成本输出。缺失字段标未知、不推算价格；成本采集失败不重新调用模型、不影响业务结论。

| 需求 | 对话示例 |
| --- | --- |
| SD 查询附带成本统计 | `$SD 只读统计近 7 天各状态订单数；另附成本简报` |
| PLE 交付附带成本统计 | `$PLE 修改筛选接口后独立验收；交付时附成本简报` |

成本简报可在 SD 交付正文或 PLE 检查点的可选成本表中给出，均以独立会话最新有效值为准。

## 收录技能

| Skill | 工作方式 |
| --- | --- |
| [PP](./skills/PP/SKILL.md) | 严格只读规划：高级 Agent 记录基线、精准调研并落盘自包含只读 `plan.md`、预建 `result.md` 回写模板与交接指令到 `.agent-plans/pp/<时间>_<任务>/`，由用户交给交互式 CodeBuddy 执行（严禁修改业务代码，避免与执行产生歧义）。 |
| [VR](./skills/VR/SKILL.md) | 独立验收与返工提示：与 `PP` 配套，自动定位 `.agent-plans/pp/` 最新计划并读取同目录 `result.md`（含待确认项），对照 `plan.md` 与基线核对 diff、独立跑定向验证、落盘 `verify.md`；有缺口时输出精简返工提示词追加 `result.md` 返工轮次。 |
| [SD](./skills/SD/SKILL.md) | 变更模式：记录轻量 Git 基线，直接交给子 Agent 实现与验证，再核对可归属的改动和验证结果。已有变更重叠时只查看相关文件。最多补救一次。查询模式：经只读 MCP 查数据库或读取、汇总本地文件，子 Agent 只返回结论与证据，主 Agent 抽查并确认无写入。 |
| [PLE](./skills/PLE/SKILL.md) | 主 Agent 规划、子 Agent 只读审核、独立会话执行、主 Agent 验收。最多两次审核、两轮返工。检查点与方案默认按时间保存在 `.agent-plans/ple/<时间>_<任务>/`，记录实际目录及每项验收结果，可从未完成阶段继续。 |
| [codebuddy-delegate](./skills/codebuddy-delegate/SKILL.md) | 统一 CodeBuddy 的模型选择、角色权限、首次调用、续聊和结果判定。复审沿用只读权限。可用模型见 [模型表](./skills/codebuddy-delegate/references/models.md)。 |

## 安装

### Antigravity 全局安装

Windows PowerShell

```powershell
git clone https://github.com/RyseQ1u/agent-skills.git
New-Item -ItemType Directory -Force "$HOME/.gemini/config/skills" | Out-Null
Copy-Item -Recurse -Force ./agent-skills/skills/* "$HOME/.gemini/config/skills/"
```

macOS 或 Linux

```bash
git clone https://github.com/RyseQ1u/agent-skills.git
mkdir -p ~/.gemini/config/skills
cp -r ./agent-skills/skills/* ~/.gemini/config/skills/
```

> 从旧版本升级时，复制命令不会删除已拆分的旧 `PV` 目录。请手动删除各宿主技能目录中的 `PV`（如 `~/.gemini/config/skills/PV`、`~/.codex/skills/PV`），否则旧的“出计划 + 验收”混合技能仍会被触发。

### 单项目安装

将技能目录复制到目标项目的 `.agents/skills/`。使用 CodeBuddy 后端时，一并安装 `codebuddy-delegate`。先运行 `codebuddy --version` 和 `codebuddy --help` 检查安装与版本，并确认账户已登录、模型可用。`SD` 和 `PLE` 默认使用 CodeBuddy，也可在请求中指定其他具备等效权限的子 Agent。

### Codex CLI 安装

Codex 技能位置：用户级 `~/.agents/skills/`、项目级 `.agents/skills/`；若 `~/.codex/skills/` 下已有能被 CLI 识别的副本，避免重复安装。安装后用 `/skills` 确认已加载，再按上节的 `$SD`、`$PLE`、`$PP`、`$VR`、`$codebuddy-delegate` 调用。这里只描述安装位置，不修改任何实际配置，也不改动技能名称。

## 启用数据库查询（SD 查询模式）

前提：本机已配置**只读**数据库 MCP 服务（只读账号或仅暴露查询工具），且 CodeBuddy 可通过 `--mcp-config` 加载。**先遵循宿主及项目的数据访问规则：宿主要求用 `database-query` 时优先使用它**；核对宿主注册名、环境与项目映射，区分宿主注册名与 CodeBuddy 已授权配置文件两个概念。连接断开或缺失先诊断并按原配置修复，不创建重复连接。本仓库示例一律占位符，不含真实项目、库名、连接串或个人配置路径。

是否委派由规则与用户授权决定，与 [SD 查询模式](./skills/SD/SKILL.md) 第 4 节一致：用户明确指定 CodeBuddy 且只读配置合规可用时正常委派给 SD；明确指定 CodeBuddy 但配置不可用时报告阻塞并询问，不猜测、不绕过；用户未限定执行方时，根据宿主/项目规则、现有配置与任务规模决定是否委派；仅宿主可查且规则允许、用户未限定执行方时，主 Agent 可直接查询并披露执行方与依据；用户禁止委派时不得委派。无法确认只读的服务禁止派发。可把以下**占位符**模板固化为个人全局规则或记忆（如 Antigravity 的 `/learn`），让 Agent 每次对话都能取得映射：

```markdown
数据库查询优先遵循宿主/项目规则；宿主要求 database-query 时先使用它。
宿主注册名：<db-server>；环境：<开发/测试/生产>；项目映射：<按项目规则填写>
CodeBuddy 侧（仅在用户允许且配置已核实只读时使用）：MCP 配置文件 <只读DB配置路径>，服务名 <db-server>，查询工具 mcp__<db-server>__<query-tool>
```

**禁止提取或复制凭据**。凭据只保留在已授权的 MCP 配置或其引用的环境变量中，不要写进规则、记忆或仓库示例。查询规范（先确认方言、MySQL `LIMIT`、Oracle 11g `ROWNUM` 等）见 [SD 查询模式](./skills/SD/SKILL.md)。

## 可选 AGENTS.md 路由模板

以下模板仅作参考，按需复制到宿主的项目级 `AGENTS.md`；本仓库不创建或修改实际配置文件：

```markdown
# 技能路由（可选）

- 用户要求小改动直接交给子 Agent、或要求读大量本地文件只返回结论：使用 `SD` 直接委派（`$SD`）。
- 用户要求先出方案、审方案、再实施并独立验收：使用完整 `PLE` 流程（`$PLE`）。
- 用户只要计划、明确不改代码：使用 `PP`（`$PP`）落盘 `plan.md`，交给交互式 CodeBuddy 执行。
- 用户只要验收或返工提示：使用 `VR`（`$VR`），不直接改业务代码。
- 用户明确要求由 CodeBuddy CLI 执行：按 `codebuddy-delegate`（`$codebuddy-delegate`）选择模型、角色与权限，不用宿主内置子 Agent 替代。
- 普通代码分析、咨询和闲聊：不派发子 Agent，直接回答；仅当明确要求委派时再触发上述技能。
- 数据库查询：宿主/项目规则优先；宿主要求 `database-query` 时先使用它。用户明确指定 CodeBuddy 且只读配置合规可用时正常走 `SD` 查询模式，配置不可用时报告阻塞；用户未限定执行方时按宿主规则、配置与任务规模决定是否委派；仅宿主可查且规则允许、用户未限定执行方时可主 Agent 直接查询并披露；用户禁止委派时不得委派；无法确认只读时禁止派发。禁止提取凭据或创建重复连接。
```

## 计划归档与结果回写（`.agent-plans/`）

`PP` / `VR` / `PLE` 的产物默认按时间归档在**当前项目根目录**下（不再默认落到项目外），目录名以 `YYYY-MM-DD_HHmm_<slug>` 开头，按名称倒序即可浏览历史（同分钟冲突时自动补秒或序号 `-2`）：

```text
<项目根目录>/.agent-plans/
├── pp/<run-id>/
│   ├── plan.md      # 规划 Agent 产出，只读，执行方禁止修改
│   ├── result.md    # 执行方按轮次回写改动、验证结果、偏离与待确认项
│   └── verify.md    # VR 独立验收记录与待确认项核查结论
└── ple/<run-id>/
    ├── checkpoint.md
    └── plan.md
```

- **Git 本地隔离**：首次创建前检查 `git check-ignore -q .agent-plans/`，未忽略则通过 `git rev-parse --git-path info/exclude` 定位本地排除文件并幂等追加 `.agent-plans/`；**绝不自动修改受版本控制的 `.gitignore`**。若沙箱禁止写入 `.git/`，按提示手动加入 `.git/info/exclude` 或个人全局 ignore；非 Git 目录跳过。
- **外部路径覆盖与兼容**：支持用户显式指定外部计划目录；项目内不可写时回退 `$env:LOCALAPPDATA/agent-skills/...` 或宿主持久可写区。`VR` 与 `PLE` 恢复继续完全兼容旧版项目外路径。
- **协作闭环**：`PP` 先生成只读 `plan.md` 与预建 `result.md` 模板并给出交接指令 → 交互式 CodeBuddy 按计划实现后回写 `result.md`（返工追加新轮次，不覆盖历史）→ 输入 `/VR` 自动定位最新运行目录，读取 `plan.md` 与 `result.md`（含待确认项）、核对 diff 并独立验证，写入 `verify.md` 并逐条给出待确认项核查结论；未通过时输出返工提示，修复后再次 `/VR` 复验。
- `.agent-plans/` 属于技能管理目录，不纳入业务变更清单，也不得加入 Git 暂存区。

## PLE 中断恢复

CodeBuddy 会话目录被宿主沙箱拦截时，Agent 会申请仅该条命令在沙箱外运行，复审继续保持只读。审批被拒或无法发起时，工作流暂停并保留已有进度。

启动时会给出检查点绝对路径。重新打开对话后，将这个路径交给 Agent；未提供路径时优先扫描 `<项目根目录>/.agent-plans/ple/` 下的未完成运行（唯一则直接定位，多个则列出候选请用户确认），并兼容旧版项目外检查点。检查点和方案默认按时间保存在 `<项目根目录>/.agent-plans/ple/<YYYY-MM-DD_HHmm>_<slug>/`，通过 `.git/info/exclude` 与业务变更隔离，业务目录保持独立；worktree 模式下仍保留在宿主项目根目录，支持外部目录覆盖。检查点记录角色、Session ID、执行目录、状态与已用轮次。恢复时，Agent 先核实原进程及现场，核对实际执行目录、Git 状态及已有证据，再接回结果或从待完成步骤补做；旧检查点缺字段时按公共委派规则安全恢复，禁止按 `.jsonl` 最近修改时间猜 ID，保留先前轮次与证据。若代码已实现且只剩补测，直接在原目录验收。若途中有相关改动，受影响的旧验证需要补跑。隔离 worktree 的结果及验收路径会在交付时列出。详见 [检查点规范](./skills/PLE/references/checkpoint.md)。

## License

[MIT](./LICENSE) © RyseQ1u
