# agent-skills

由 **RyseQ1u** 维护的 Agent Skills 合集，用于通过子 Agent 交付代码、文档和其他项目任务。支持在 Antigravity 等可加载 `SKILL.md` 的宿主中使用。

## 快速开始

| 需求 | 对话示例 |
| --- | --- |
| 小改动，直接派发并自测 | `/SD 修复清空筛选后页码未重置的问题，并跑相关测试` |
| 跨模块改动，需要先审方案再实施 | `/PLE 修改项目列表的筛选接口，先审方案，再执行并独立验收` |
| 指定 CodeBuddy 做一项任务 | `用 CodeBuddy 只读排查这段日志，返回原因和代码位置` |
| 继续未完成的 PLE | `继续 PLE，检查点是 <checkpoint.md 的绝对路径>` |

如果宿主没有注册原生斜杠命令，可直接用自然语言要求“按 SD 直接委派”或“按 PLE 审核方案并执行”。普通代码分析可以直接描述问题，需要 CodeBuddy 委派时再明确指定。

## 收录技能

| Skill | 工作方式 |
| --- | --- |
| [SD](./skills/SD/SKILL.md) | 记录轻量 Git 基线，直接交给子 Agent 实现与验证，再核对可归属的改动和验证结果。已有变更重叠时只查看相关文件。最多补救一次。 |
| [PLE](./skills/PLE/SKILL.md) | 主 Agent 规划、子 Agent 只读审核、独立会话执行、主 Agent 验收。最多两次审核、两轮返工。检查点记录实际目录及每项验收结果，可从未完成阶段继续。 |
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

### 单项目安装

将技能目录复制到目标项目的 `.agents/skills/`。使用 CodeBuddy 后端时，一并安装 `codebuddy-delegate`。先运行 `codebuddy --version` 和 `codebuddy --help` 检查安装与版本，并确认账户已登录、模型可用。`SD` 和 `PLE` 默认使用 CodeBuddy，也可在请求中指定其他具备等效权限的子 Agent。

## PLE 中断恢复

CodeBuddy 会话目录被宿主沙箱拦截时，Agent 会申请仅该条命令在沙箱外运行，复审继续保持只读。审批被拒或无法发起时，工作流暂停并保留已有进度。

启动时会给出检查点绝对路径。重新打开对话后，将这个路径交给 Agent。检查点和方案保存在宿主可跨会话访问的本地位置，业务目录保持独立。恢复时，Agent 先核对实际执行目录、Git 状态及已有证据，再从待完成步骤继续。若代码已实现且只剩补测，直接在原目录验收。若途中有相关改动，受影响的旧验证需要补跑。隔离 worktree 的结果及验收路径会在交付时列出。详见 [检查点规范](./skills/PLE/references/checkpoint.md)。

## License

[MIT](./LICENSE) © RyseQ1u
