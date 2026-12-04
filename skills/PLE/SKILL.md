---
name: PLE
description: >-
  Plan a development change, get a read-only subagent review, delegate the
  approved implementation, and verify it independently. Use for /PLE or when
  the user requests this full workflow. Resume an interrupted run from its
  saved checkpoint when requested.
---

# PLE（Plan → Review → Execute）

> Author: [RyseQ1u](https://github.com/RyseQ1u)

适合跨模块或需要审查与独立验收的开发任务。主 Agent 负责方案、审核结论核对和最终验收，子 Agent 按角色执行。默认使用 [codebuddy-delegate](../codebuddy-delegate/SKILL.md)。**禁止自动调用或回退到宿主本地/内置子 Agent**：仅当用户明确指定，或 CodeBuddy 不可用/受阻且**经用户明确确认后**，才可使用其他具备等效权限的子 Agent 并报告实际使用者；未获确认前应暂停并询问用户。

方案审核最多两次，包含初审。实现后最多两轮返工。通过审核后在授权范围内继续执行。不可逆操作和任务范围变化按原有授权处理。

CodeBuddy 会话写入触发宿主审批时，按公共委派规则处理。审批被拒或无法发起时，把受阻阶段写入检查点并暂停。该情形不适用其他子 Agent 的回退规则。审批前未启动的评审或返工不消耗轮次。

## 1. 规划与初始化

读取 [检查点规范](references/checkpoint.md)，创建运行记录。只读调研后保存方案，包括用户要求、范围、修改位置、实施顺序、审查重点和可执行的验收清单。每个关键验收项给一个简短编号。记录宿主项目目录、实际执行目录、Git 基线及已有变更。若需隔离，先确定基线并建立实际 worktree，再将其绝对路径用于实现、返工和验收。

## 2. 只读审核

1. 把方案交给新的 Reviewer 会话。要求结合实际代码并按 `APPROVE` 或 `REVISE` 返回结论，列出尚未解决的 Blocker、Major、Minor，每项附位置或依据。
2. 初审有问题时，核对反馈，修订方案，并按公共委派规则用 Reviewer 权限续聊复审。调用失败、超时或缺少有效结论可在剩余审核次数内恢复。
3. 有效审核结论且无未解决的 Blocker 或 Major 可放行。仅余 Minor 时记录后继续。轮次耗尽仍有阻塞，或仍无有效审核结果时，保留检查点并报告。保存最终方案、结论和审核轮次后才进入实现。

## 3. 委派执行

1. 新开 Implementer 会话，交付定稿方案、执行目录、已有改动保护和每项验收要求。所有调用按公共委派规则。子 Agent 回传改动路径及各验收命令的运行结果，主 Agent 记录实际目录、会话及待验收项。
2. 调用前写入进行中的检查点，返回后更新。调用中断时，先确认旧执行是否仍在运行，再检查磁盘实际改动。已落地的内容进入验收，部分实现只补剩余任务。

## 4. 独立验收与返工

1. 在实际执行目录检查 `HEAD`、`git status --porcelain=v1 --untracked-files=all`、暂存和未暂存 diff，并核对新增文件。依据基线和定稿方案核对范围，重点检查接口一致性和关键边界。已有变更和任务变更重叠时按保存的基线比对。
2. 按验收编号记录执行者、命令或检查依据、结果。主 Agent 独立运行至少一项最能验证核心需求的检查。耗时全量项可采用子 Agent 回传的简洁证据。若无法运行独立检查，记录原因及尚未确认的结果。每项验证完成后更新检查点。
3. 有缺陷时复用 Implementer 精准返工。纯补测优先直接运行相应命令。每次返工后重新核对实际 diff，并将受影响的旧验证标为待验证。两轮返工后仍失败时，保留修改和检查点，报告具体阻塞。

## 5. 交付与恢复

交付注明方案审核和返工轮次、实际改动及其目录、验收人和验证结果。所有必需验证通过后才记录为完成。存在失败、缺证据或未运行项时，给出检查点绝对路径及待做事项。

用户要求继续时，读取指定检查点。只有一个可辨认的未完成运行时，可按项目路径定位它。按 [恢复规则](references/checkpoint.md#恢复) 核对工作区和验证证据，再从首个未完成步骤继续。
