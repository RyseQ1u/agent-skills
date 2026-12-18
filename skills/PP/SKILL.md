---
name: PP
description: >-
  READ-ONLY planning skill: research the codebase and write a self-contained
  read-only plan.md under .agent-plans/pp/<timestamp>_<slug>/ plus a
  pre-created result.md write-back template and a handoff prompt for manual
  execution in interactive CodeBuddy. Use for /PP. NEVER edit repository source
  files, NEVER implement the change, and NEVER invoke codebuddy -p.
---

# PP（Plan & Prompt）只读出计划

> Author: [RyseQ1u](https://github.com/RyseQ1u)

> **硬性约束（严格只读）**：本 Skill **只负责调研并输出可执行计划，严禁修改任何业务代码、配置、文档或受版本控制的 `.gitignore`，严禁直接实现代码、严禁自动调用 `codebuddy -p`**。唯一允许的写入是：
>
> 1. 在运行目录 `<项目根目录>/.agent-plans/pp/<YYYY-MM-DD_HHmm>_<slug>/`（或用户显式指定的外部计划目录）写入 `plan.md` 与 `result.md`；
> 2. 若当前为 Git 仓库且 `git check-ignore -q .agent-plans/` 未忽略，向 `git rev-parse --git-path info/exclude` 幂等追加 `.agent-plans/`（仅写本地未跟踪排除文件，绝不修改 `.gitignore`；若沙箱阻止写入 `.git/` 则跳过并在回复中一次性提示用户手动加入 `.git/info/exclude` 或个人全局 ignore）。
>
> - 用户请求中的“实现、修复、新增”等动词只描述**计划目标**，不构成执行授权。
> - 同一会话中用户随后要求“开始执行”时，仍不在本 Skill 内实现：提醒用户把交接指令交给交互式 CodeBuddy，或明确改用 `SD`/`PLE`。
> - 落盘并给出交接指令后立即结束，不要继续执行计划。

适合由高级 Agent 完成调研与方案设计，再由用户将计划交给**交互式 CodeBuddy** 执行（无 headless `-p` 轮次截断与黑盒等待）；执行方完成后在同目录 `result.md` 回写结果与待确认项，再由 [VR](../VR/SKILL.md) 独立验收并落盘 `verify.md`。

## 执行步骤

1. **记录基线**：在实际项目目录运行只读命令（仅限 `git`、`rg`、读文件等不改写工作区的命令；构建、测试、安装依赖、格式化、代码生成一律不运行，验证命令只写进计划）记录项目绝对路径、当前 `HEAD`（无提交时注明）与 `git status --porcelain=v1 --untracked-files=all`。`.agent-plans/` 属于技能管理目录，不纳入业务变更清单（但后续 `VR` 会核查其未被误 `git add`）。
   - **脏工作区前置提醒**：排除 `.agent-plans/` 后，若工作区未提交改动与未跟踪文件总数较多（如超过 10 个），在逐条采集指纹与生成 `plan.md` 前，先**暂停并告知数量摘要**（区分已修改/已暂存与未跟踪文件数），建议用户先 `git commit`、`git stash`，或将批量未跟踪产物加入 `.gitignore`，以保持基线精简并便于后续 `VR` 核对改动归属；同时询问是先整理工作区后再继续，还是直接基于当前工作区出计划。若用户明确要求继续（或调用时已说明不提交直接出计划），再按下方规则记录完整基线。**严禁代用户执行 `git commit`、`git stash` 或修改 `.gitignore`**。
   - **基线记录规则**：工作区干净时直接注明无已有变更即可；存在既有变更时记录**所有**已有变更路径并默认全部保护：对每条已有路径记录暂存条目（`git ls-files --stage -- <path>`）和工作区指纹（`git hash-object --no-filters -- <path>`），未跟踪文件同样取指纹，删除标为缺失，重命名保留新旧两端。仅当用户明确获准在既有修改上增量工作时，对应路径才可重叠，并附最小必要、无敏感内容的原始片段或差异供执行方比对归属。无法安全保存片段时标记归属限制。指纹只证明内容变化，不单独证明归属；写入 `plan.md` 供后续 `VR` 验收对照。
2. **精准只读调研**：用 `rg` 和读文件定位目标文件、参考实现路径与关键行号、项目约定（接口格式、测试命令、虚拟环境解释器路径），把需要摸底的信息一次查清，减少执行侧搜索消耗。
3. **落盘只读 `plan.md` 与预建 `result.md`**：
   - **目录规范**：默认运行目录为 `<项目根目录>/.agent-plans/pp/<YYYY-MM-DD_HHmm>_<slug>/`，其中 `<run-id>` 为 `YYYY-MM-DD_HHmm_<slug>`，`<slug>` 是简短、无空格、无 Shell 特殊字符的任务标识，按目录名倒序即可浏览历史计划；同分钟冲突时自动补秒 `YYYY-MM-DD_HHmmSS_<slug>` 或序号 `-2`。支持用户显式指定外部计划根目录覆盖默认位置；若项目内不可写，回退至 `$env:LOCALAPPDATA/agent-skills/pp/<run-id>/` 或宿主持久可写区，仍不可写则在回复中完整输出计划与模板内容，不得改写业务仓库内其他文件。
   - **Git 本地隔离**：首次在项目内创建 `.agent-plans/` 前，先运行 `git check-ignore -q .agent-plans/`；若尚未被忽略，通过 `git rev-parse --git-path info/exclude` 定位本地排除文件（兼容普通仓库与 worktree）并幂等追加 `.agent-plans/`。**绝不自动修改受版本控制的 `.gitignore`**。若宿主沙箱禁止写入 `.git/` 目录则跳过，并在回复中一次性提醒用户手动加入 `.git/info/exclude` 或个人全局 ignore；目录非 Git 仓库时直接跳过该步骤。
   - **内容约束**：禁止写入任何凭据、Token 或原始敏感数据。
   - **`plan.md` 执行方声明**（首行）：`本计划由交互式 CodeBuddy（或用户指定的其他执行 Agent）执行；规划 Agent 不执行本计划。执行方禁止修改本文件，执行完成后请将结果与待确认项回写至同目录 result.md。`
   - **`plan.md` 必含项**：
     - **项目目录与 Git 基线**：项目绝对路径、执行目录、`HEAD`（无提交注明）、派发前已变更路径清单及其索引条目/工作区指纹。
     - **目标与边界**：要做什么、明确不做什么（禁止顺手修改未指定的文档或无关代码）。
     - **精确文件清单**：待新增/修改的文件路径，以及需参考的现有文件路径与行号。
     - **已有改动保护**：明确列出基线中已修改的文件，默认禁止触碰；仅列出获准增量工作的路径及归属比对片段或差异，无法安全保存时注明归属限制。
     - **实现要点与环境**：关键接口/数据结构/边界条件；涉及 Python/Node 脚本时写明项目虚拟环境路径（如 `.venv/Scripts/python.exe`）及禁止擅自安装依赖。
     - **定向验收命令**：给出 1 条或少量可独立执行的验证命令；明确禁止 `git commit` / `git push`。
     - **回写约定**：明确 `result.md` 路径（与 `plan.md` 同目录）、禁止修改 `plan.md`、禁止将 `.agent-plans/` 加入暂存区、禁止写入凭据或敏感数据。
   - **同目录预建 `result.md` 模板**（按原样写入）：

     ```markdown
     # 执行结果回写 — <run-id>

     > 对应计划：`./plan.md`（只读，禁止修改）
     > 填写说明：请执行方在每轮执行/返工完成后按以下结构回写本文件（返工请追加新轮次章节，不要覆盖历史轮次），禁止写入凭据或敏感数据。

     ## 第 1 轮执行结果

     - **状态**：`待执行`（完成后改为 `DONE` / `PARTIAL` / `BLOCKED`）
     - **执行方 / 模型**：
     - **完成时间**：

     ### 1. 实际改动清单
     - （列出新增/修改/删除的业务文件路径及简短说明）

     ### 2. 验证命令与结果
     | 验证项 | 执行命令 | 状态（通过/失败/未运行） | 关键输出摘要 |
     | --- | --- | --- | --- |
     | V1 | | | |

     ### 3. 偏离计划与原因（如有）
     - 无

     ### 4. 待确认项（需主 Agent / 用户确认）
     - [ ] （列出未决问题、假设前提、环境限制、边界取舍或需人工复核的事项；无则填“无”）

     ### 5. 备注 / 阻塞说明（如有）
     - 无
     ```
4. **输出交接指令并停止**：向用户回复运行目录，以及 `plan.md` 与 `result.md` 的绝对路径，并在代码块中附一段**供用户复制给交互式 CodeBuddy** 的启动指令（这段文字是给 CodeBuddy 的，不是本 Agent 的指令），例如：

   ```text
   请先阅读 <plan.md 绝对路径> 并严格按计划实现（禁止修改 plan.md、禁止修改计划外文件、禁止执行 git commit/push，也不要将 .agent-plans/ 加入暂存区）。完成后，请将实际改动路径、验证命令结果、偏离说明及所有待确认项按模板回写至同目录的 <result.md 绝对路径>（勿写凭据）。
   ```

   提示用户执行完成后直接输入 `/VR`（自动定位最新计划与 `result.md`）或 `/VR <run-dir 或 plan.md 路径>` 即可验收，无需手动复制执行结果。
