---
name: VR
description: >-
  Independently verify changes implemented from a PP plan.md (check git diff
  against baseline and scope, run targeted verification commands) and output a
  concise rework prompt for interactive CodeBuddy if defects remain. Use for
  /VR after execution finishes. Do NOT implement or rewrite features directly.
---

# VR（Verify & Rework）独立验收与返工提示

> Author: [RyseQ1u](https://github.com/RyseQ1u)

> **职责边界**：本 Skill **只负责对照计划验收改动与输出返工提示，不直接替代交互式 CodeBuddy 编写/重写业务代码，不擅自 `git commit`/`git push`，也不自动调用 `codebuddy -p`**。

与 [PP](../PP/SKILL.md) 配套使用：在交互式 CodeBuddy 按 `plan.md` 执行完成后，由高级 Agent 独立核对改动并运行验证。

## 执行步骤

1. **读取计划与原始基线**：读取用户提供的 `plan.md` 绝对路径（若当前会话刚由 `PP` 生成则直接沿用），确认目标范围、参考约定、原始基线 `HEAD`、派发前已有变更清单及其索引条目/工作区指纹（含未跟踪指纹、删除缺失、重命名两端）。复验始终以这份**原始基线**为准，不用执行后的状态覆盖。找不到 `plan.md` 时询问用户路径，不要自行补出计划，也不要转去实现。
2. **核对实际改动**：在项目目录分别检查 `git status --porcelain=v1 --untracked-files=all`、`git diff --cached`（已暂存）、`git diff`（未暂存）与未跟踪内容；用 `git diff --stat` 看汇总，并核对关键 diff。检查 `HEAD` 是否相对基线漂移；已提交的变化改为对比基线提交，无初始提交时避免引用 `HEAD`。对原有修改先比对记录的索引条目与工作区指纹，再查关联片段；属于 SD 查询模式时复用这些路径指纹，**禁止仅凭 `git status` 一致宣称无任何写入**。逐项核对：
   - 计划要求的功能、接口与边界是否全部落地；
   - 是否误碰基线已有改动或越界修改了无关文件/文档；
   - 改动是否符合计划中注明的代码风格与环境约束。
   无法归属的路径标为未确认并说明差异，不猜测归属。
3. **独立验证**：主 Agent 独立运行 `plan.md` 中的核心定向验证命令（耗时全量项可结合执行侧回报的证据并明确注明未独立复跑的部分）。逐项区分**已运行、失败、未验证**三种状态，未运行不得记为通过。
4. **输出结论**：
   - **通过**：简述可归属的改动路径、实际执行的验证命令与结果，交付完成（不擅自提交）。
   - 即使缺陷很小（如漏改一行），也不由本 Agent 直接修改，统一写进返工提示。
   - 复验时仍以 `plan.md` 中的原始基线为准，核对累计改动，并重跑受返工影响的验证。
   - **未通过**：直接输出一份**精简返工提示词**（仅列具体缺陷、精确文件与行号、需重跑的验证命令），供用户直接贴回同一交互式 CodeBuddy 会话修复；修复完成后再次运行 `/VR` 复验。
