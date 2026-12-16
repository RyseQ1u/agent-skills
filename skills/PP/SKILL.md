---
name: PP
description: >-
  READ-ONLY planning skill: research the codebase and write a self-contained
  plan.md plus a copy-paste prompt for manual execution in interactive
  CodeBuddy. Use for /PP. NEVER edit repository source files, NEVER implement
  the change, and NEVER invoke codebuddy -p.
---

# PP（Plan & Prompt）只读出计划

> Author: [RyseQ1u](https://github.com/RyseQ1u)

> **硬性约束（严格只读）**：本 Skill **只负责调研并输出可执行计划，严禁修改任何业务仓库文件、严禁直接实现代码、严禁自动调用 `codebuddy -p`**。唯一允许的写入是在**项目外持久目录**落盘 `plan.md`。落盘并给出交接指令后立即结束，不要继续执行计划。
>
> - 用户请求中的“实现、修复、新增”等动词只描述**计划目标**，不构成执行授权。
> - 同一会话中用户随后要求“开始执行”时，仍不在本 Skill 内实现：提醒用户把交接指令交给交互式 CodeBuddy，或明确改用 `SD`/`PLE`。

适合由高级 Agent 完成调研与方案设计，再由用户将计划交给**交互式 CodeBuddy** 执行（无 headless `-p` 轮次截断与黑盒等待），执行完成后使用 [VR](../VR/SKILL.md) 独立验收。

## 执行步骤

1. **记录基线**：在实际项目目录运行只读命令（仅限 `git`、`rg`、读文件等不改写工作区的命令；构建、测试、安装依赖、格式化、代码生成一律不运行，验证命令只写进计划）记录项目绝对路径、当前 `HEAD`（无提交时注明）与 `git status --porcelain=v1 --untracked-files=all`。记录**所有**已有变更路径，默认全部保护：对每条已有路径记录暂存条目（`git ls-files --stage -- <path>`）和工作区指纹（`git hash-object --no-filters -- <path>`），未跟踪文件同样取指纹，删除标为缺失，重命名保留新旧两端。仅当用户明确获准在既有修改上增量工作时，对应路径才可重叠，并附最小必要、无敏感内容的原始片段或差异供执行方比对归属。无法安全保存片段时标记归属限制。指纹只证明内容变化，不单独证明归属；写入 `plan.md` 供后续 `VR` 验收对照。
2. **精准只读调研**：用 `rg` 和读文件定位目标文件、参考实现路径与关键行号、项目约定（接口格式、测试命令、虚拟环境解释器路径），把需要摸底的信息一次查清，减少执行侧搜索消耗。
3. **落盘自包含计划**：在项目外持久目录写入 `plan.md`（如 `$env:LOCALAPPDATA/agent-skills/pp/<run-id>/plan.md`，避免落入业务仓库，禁止包含凭据）。宿主沙箱禁止写入项目外目录时，申请仅该次写入的审批；被拒则在回复中完整输出计划内容，**不得改写到业务仓库内**。计划必须包含：
   - **执行方声明**（首行）：`本计划由交互式 CodeBuddy 执行；规划 Agent 不执行本计划。`
   - **项目目录与 Git 基线**：项目绝对路径、执行目录、`HEAD`（无提交注明）、派发前已变更路径清单及其索引条目/工作区指纹。
   - **目标与边界**：要做什么、明确不做什么（禁止顺手修改未指定的文档或无关代码）。
   - **精确文件清单**：待新增/修改的文件路径，以及需参考的现有文件路径与行号。
   - **已有改动保护**：明确列出基线中已修改的文件，默认禁止触碰；仅列出获准增量工作的路径及归属比对片段或差异，无法安全保存时注明归属限制。
   - **实现要点与环境**：关键接口/数据结构/边界条件；涉及 Python/Node 脚本时写明项目虚拟环境路径（如 `.venv/Scripts/python.exe`）及禁止擅自安装依赖。
   - **定向验收命令**：给出 1 条或少量可独立执行的验证命令；明确禁止 `git commit` / `git push`。
4. **输出交接指令并停止**：向用户回复 `plan.md` 的绝对路径，并在代码块中附一段**供用户复制给交互式 CodeBuddy** 的启动指令（这段文字是给 CodeBuddy 的，不是本 Agent 的指令），例如：

   ```text
   请先阅读 <plan.md 绝对路径> 并严格按计划实现，不要修改计划外文件、不要执行 git commit；完成后汇报改动路径及验收命令结果。
   ```

   提示用户执行完成后使用 `/VR <plan.md 绝对路径>` 回到高级 Agent 验收。
