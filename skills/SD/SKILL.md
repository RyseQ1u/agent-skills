---
name: SD
description: >-
  Directly delegate a clear, bounded change to a subagent for implementation and
  verification. Use for /SD or when the user asks to hand off a change directly
  without a planning or review loop.
---

# SD（Sub Do）快速委派

> Author: [RyseQ1u](https://github.com/RyseQ1u)

适合范围明确的小改动。主 Agent 做轻量工作区检查和验收，子 Agent 自行定位、实现与验证。

## 1. 记录基线并派发

1. 在实际执行目录记录当前 `HEAD`（如有）和 `git status --porcelain=v1 --untracked-files=all`。工作区已有改动时，为现有变更路径记录暂存条目（`git ls-files --stage -- <path>`）和工作区文件哈希（`git hash-object --no-filters -- <path>`）。已有改动很多时优先记录可能重叠的路径。删除的文件记录为缺失。快照留在宿主临时区。
2. 按用户原始要求直接派发给 Implementer。任务单写明目标、相关文件（主 Agent 尽量先用 `rg` 预定位精确文件路径与目录边界，减少子 Agent 盲目探索）、已有改动保护、最小修改范围和定向验证命令。返回实际目录、改动路径、验证命令和结果。默认在该目录执行，本流程也允许用户显式指定隔离目录。
3. 默认使用 [codebuddy-delegate](../codebuddy-delegate/SKILL.md)，按其中规则调用和续聊。**禁止自动调用或回退到宿主本地/内置子 Agent**：仅当用户明确指定，或 CodeBuddy 不可用/受阻且**经用户明确确认后**，才可选用其他可用且具备等效权限的子 Agent，沿用同样的任务单和验收条件，并说明实际使用者；未获确认前应暂停并询问用户。会话写入审批被拒或无法发起时按公共规则暂停，该情形不适用回退或补救。

## 2. 快速验收

1. 在执行目录复查 `HEAD` 和 `git status --porcelain=v1 --untracked-files=all`。把派发前后状态与子 Agent 报告对照，覆盖暂存、未暂存及未跟踪文件。统计量可用 `git diff --stat HEAD` 查看已跟踪的差异。没有初始提交时分别查看 `git diff --stat` 和 `git diff --cached --stat`。
2. 对照已保存的暂存条目和哈希，发现重叠或意外变化时仅核对相关路径。此前已变更且缺少内容基线的路径，按已核查的范围说明归属。文案或纯配置调整可以定向核对。行为改动需有对应验证证据。预期需要改动而状态无变化时，核对目标是否原本已满足。
3. 证据齐全则交付。缺少验证或存在局部缺陷时最多补救一次，优先复用现场与会话，只派发剩余动作。确认影响已扩大到多个模块或需要方案取舍时，报告现有改动和影响范围，建议转入 PLE，按用户授权接续。补救后仍未通过时说明已完成内容和具体阻塞。

## 3. 交付

简述结果、实际使用的子 Agent、可归属的改动，以及验证命令和结果。存在归属未确认、未运行或失败的验证时，明确指出。
