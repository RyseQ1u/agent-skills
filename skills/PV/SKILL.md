---
name: PV
description: >-
  Plan a development change into a self-contained plan file for manual execution
  in interactive CodeBuddy (or another coding agent), then independently verify
  the resulting diff and tests. Use for /PV when the user wants a senior agent
  to plan and verify while running execution interactively.
---

# PV（Plan & Verify）计划与独立验收

> Author: [RyseQ1u](https://github.com/RyseQ1u)

适合希望由高级 Agent 负责**调研规划**与**最终验收**，而把代码实现交给**交互式 CodeBuddy**（无 headless `-p` 轮次截断、无黑盒等待、随时可插话）执行的开发任务。本 Skill 不自动调用 `codebuddy -p`。

## 0. 阶段判定

| 触发 | 流程 |
|---|---|
| 新需求 / 出计划（如 `/PV 实现……`） | 第 1 节：调研、落盘 `plan.md` 并给出交接指令 |
| 执行完成回验收（如 `/PV 验收` 或给出 `plan.md` 路径） | 第 2 节：核对 diff、独立验证，必要时给返工提示 |

## 1. 出计划（Plan & Handoff）

1. **记录基线**：在实际项目目录记录当前 `HEAD` 与 `git status --porcelain=v1 --untracked-files=all`，记下已有变更路径以防执行阶段误碰。
2. **精准调研**：主 Agent 用只读工具定位目标文件、参考实现路径与关键行号、项目约定（如测试命令、虚拟环境解释器路径），把需要摸底的信息一次查清，避免执行侧反复搜索。
3. **落盘可执行计划**：在项目外持久目录写入自包含的 `plan.md`（如 `$env:LOCALAPPDATA/agent-skills/pv/<run-id>/plan.md`，避免落入业务仓库变更，禁止包含凭据）。计划必须包含：
   - **目标与边界**：要做什么、明确不做什么（禁止顺手修改未指定的文档或无关代码）。
   - **精确文件清单**：待新增/修改的文件路径，以及需要参考的现有文件路径与行号。
   - **已有改动保护**：列出基线中已修改的文件，明确禁止触碰。
   - **实现要点与环境**：关键接口/数据结构/边界条件；若涉及 Python/Node 脚本，写明项目虚拟环境路径（如 `.venv/Scripts/python.exe`）及禁止擅自安装依赖。
   - **定向验收命令**：给出 1 条或少量可独立执行的验证命令；明确禁止 `git commit` / `git push`。
4. **交付交接指令**：回复 `plan.md` 的绝对路径，并附一段可直接复制给交互式 CodeBuddy 的简短启动指令，例如：
   > 请先阅读 `<plan.md 绝对路径>` 并严格按计划实现，不要修改计划外文件、不要执行 git commit；完成后汇报改动路径及验收命令结果。

## 2. 回验收（Verify & Rework）

1. **对齐基线与计划**：读取对应 `plan.md`（若当前会话刚生成则直接沿用，新会话则按用户提供的路径读取）。
2. **核对实际改动**：在项目目录检查 `HEAD`、`git status --porcelain=v1 --untracked-files=all`、`git diff --stat` 与关键代码 diff，逐项核对：
   - 计划要求的功能、接口与边界是否全部落地；
   - 是否误碰基线已有改动或越界修改了无关文件/文档。
3. **独立验证**：主 Agent 独立运行计划中的核心定向验证命令（耗时全量项可结合执行侧回报的证据并注明）。
4. **给出结论**：
   - **通过**：简述可归属的改动路径、验证命令与实际结果，交付完成（不擅自提交）。
   - **未通过**：直接输出一份**精简返工提示词**（仅列具体缺陷、精确文件与行号、需要重跑的验证命令），供用户直接贴回同一交互式 CodeBuddy 会话修复，修复后再次回到本节验收。
