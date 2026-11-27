# agent-skills

由 **RyseQ1u** 维护的 Agent Skills 合集，遵循通用 `SKILL.md` 规范，适用于 Antigravity 等支持 Agent Skills 的 AI 编程工具。

## 收录列表

| Skill | 简介 | 目录 |
| :--- | :--- | :--- |
| `codebuddy-delegate` | 将编码、脚本、文档、调研等任务委派给本地 `codebuddy` CLI 执行，支持按任务难度自动路由模型/思考程度/上下文长度、内置与动态临时职能预设、权限收紧及省额度优化。 | [skills/codebuddy-delegate/SKILL.md](./skills/codebuddy-delegate/SKILL.md) |

## 安装方式

### 方式一：Antigravity 全局安装（所有项目生效）

将需要的 Skill 文件夹复制到全局配置目录 `~/.gemini/config/skills/`：

```powershell
# Windows (PowerShell)
git clone https://github.com/RyseQ1u/agent-skills.git
Copy-Item -Recurse .\agent-skills\skills\codebuddy-delegate "$HOME\.gemini\config\skills\"
```

```bash
# macOS / Linux
git clone https://github.com/RyseQ1u/agent-skills.git
mkdir -p ~/.gemini/config/skills
cp -r ./agent-skills/skills/codebuddy-delegate ~/.gemini/config/skills/
```

### 方式二：单项目安装（仅当前仓库生效）

将对应 Skill 目录复制到目标项目的 `.agents/skills/` 下即可。

## 自定义说明

- **`codebuddy-delegate`**：
  - 使用前需本机已安装并登录 `codebuddy` CLI（`codebuddy --version` 可正常运行）。
  - 可直接编辑 `skills/codebuddy-delegate/SKILL.md` 中的「可用模型白名单」与「难度分级与参数路由表」，替换为自己账号可用的模型。

## License

[MIT](./LICENSE) © RyseQ1u
