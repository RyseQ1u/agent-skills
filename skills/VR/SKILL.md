---
name: VR
description: >-
  Independently verify changes implemented from a PP plan.md: auto-locate and
  read .agent-plans/pp/ plan.md and result.md (including pending confirmation
  items), check git diff against baseline and scope, run targeted verification
  commands, write the acceptance record to verify.md, and output a concise
  rework prompt appended as a new result.md round if defects remain. Use for
  /VR after execution finishes. Do NOT implement or rewrite features directly.
---

# VR（Verify & Rework）独立验收与返工提示

> Author: [RyseQ1u](https://github.com/RyseQ1u)

> **职责边界**：本 Skill **只负责对照计划验收改动与输出返工提示，不直接编写/重写业务代码、配置或文档，不擅自 `git commit`/`git push`，也不自动调用 `codebuddy -p`**。唯一允许的写入是在当前运行目录写入或追加 `verify.md`。
>
> - 即使缺陷很小（如漏改一行），也不由本 Agent 直接修改，统一写进返工提示。

与 [PP](../PP/SKILL.md) 配套使用：在交互式 CodeBuddy 按 `plan.md` 执行完成并回写 `result.md` 后，由高级 Agent 独立核对改动、运行验证并落盘 `verify.md`。

## 执行步骤

1. **定位并读取计划与回写结果**：
   - 定位优先级：
     1. 用户显式提供的 `<run-dir>` 或 `<plan.md>` 路径（兼容旧版 `$env:LOCALAPPDATA/agent-skills/.../plan.md`）；
     2. 当前会话刚由 `PP` 生成则直接沿用；
     3. 未提供路径时，自动扫描 `<项目根目录>/.agent-plans/pp/` 按时间戳倒序定位最新运行目录（回复中明确披露所选 `<run-id>` 与路径；若近期有多个未验收目录且指向不明，先请用户确认）。找不到 `plan.md` 时询问用户路径，不自行补出计划，也不要转去实现。
   - 同时读取同目录的 `plan.md`（原始基线 `HEAD`、派发前已有变更清单及索引条目/工作区指纹，含未跟踪指纹、删除缺失、重命名两端；复验始终以这份**原始基线**为准，不用执行后的状态覆盖）与 `result.md`（最新一轮的状态、自述改动清单、验证输出摘要、偏离说明及**待确认项**）。
   - 若 `result.md` 缺失或状态仍为 `待执行`，不阻塞验收：记录“执行方未回写 `result.md`”，并继续执行完整的 diff 核对与独立验证。
   - **信任边界**：`result.md` 仅作为执行方自述证据与待确认项入口，不得替代主 Agent 的独立 diff 核对与核心验证；同时确认 `plan.md` 原始基线章节未被篡改，若被篡改则作为问题在结论中标出并请用户核对原始基线。
2. **核对实际改动与自述一致性**：在项目目录分别检查 `git status --porcelain=v1 --untracked-files=all`、`git diff --cached`（已暂存）、`git diff`（未暂存）与未跟踪内容；用 `git diff --stat` 看汇总，并核对关键 diff。**显式排除 `.agent-plans/` 前缀不计入业务改动**；若发现 `.agent-plans/` 被误加入 Git 暂存区（`git diff --cached` 命中），作为问题明确提醒取消暂存。检查 `HEAD` 是否相对基线漂移；已提交的变化改为对比基线提交，无初始提交时避免引用 `HEAD`。对原有修改先比对记录的索引条目与工作区指纹，再查关联片段；属于 SD 查询模式时复用这些路径指纹，**禁止仅凭 `git status` 一致宣称无任何写入**。逐项核对：
   - 计划要求的功能、接口与边界是否全部落地；
   - 是否误碰基线已有改动或越界修改了无关文件/文档；
   - 改动是否符合计划中注明的代码风格与环境约束；
   - **核对 `result.md` 自述改动路径与实际 Git 差异的一致性**，标出漏报、越界或与自述不符的项。
   无法归属的路径标为未确认并说明差异，不猜测归属。
3. **独立验证与核查待确认项**：
   - 主 Agent 独立运行 `plan.md` 中的核心定向验证命令（耗时全量项可结合执行侧回报的证据并明确注明未独立复跑的部分）。逐项区分**已运行-通过、已运行-失败、仅执行方回报（未独立复跑）、未验证**四种状态，未运行不得记为通过。
   - **逐条核查 `result.md` 中的待确认项**：可通过读代码/读 diff/运行命令客观证实的项标为`已核实`并附依据；需产品、业务或人工拍板的项标为`仍需用户确认`，并在验收结论中置顶列出。
4. **落盘 `verify.md` 与输出结论/返工提示**：
   - 在运行目录 `<run-dir>/verify.md` 创建，或按轮次追加 `## 第 N 轮验收`，禁止写入凭据或敏感数据。模板示例：

     ```markdown
     # 验收记录 — <run-id>

     ## 第 1 轮验收

     - **验收时间**：
     - **验收方 / 模型**：
     - **结论**：`通过` / `通过（含待用户确认项）` / `未通过`

     ### 1. 实际改动归属与 result.md 一致性
     - （业务改动路径归属；`.agent-plans/` 已排除且未被暂存；result.md 自述与实际 diff 的差异）

     ### 2. 独立验证
     | 验证项 | 命令 | 状态（已运行-通过/已运行-失败/仅执行方回报/未验证） | 关键输出摘要 |
     | --- | --- | --- | --- |
     | V1 | | | |

     ### 3. 待确认项核查
     | 待确认项 | 核查结论（已核实/仍需用户确认） | 依据 |
     | --- | --- | --- |
     | | | |

     ### 4. 返工缺陷摘要（未通过时填写）
     - 无
     ```
   - 结论分类：**通过**；**通过（含待用户确认项）**（功能验收通过但存在需用户拍板的事项，置顶列出）；**未通过**（存在缺陷、越界修改、验证失败或自述与实际严重不符）。
   - **通过**：简述可归属的改动路径、实际执行的验证命令与结果，交付完成（不擅自提交）。
   - **未通过**：直接输出一份**精简返工提示词**（仅列具体缺陷、精确文件与行号、需重跑的验证命令），必须明确要求执行方修复并重跑验证后，向 `<result.md 绝对路径>` 追加 `## 第 N 轮返工结果`（保留历史轮次、不要修改 `plan.md`），并提示用户修复完成后直接输入 `/VR` 复验即可。
   - 复验时仍以 `plan.md` 中的原始基线为准，核对累计改动，并重跑受返工影响的验证，在 `verify.md` 追加下一轮验收章节。
