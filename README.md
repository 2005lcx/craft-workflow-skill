# Craft Workflow (`craft-workflow`)

融合 **Lauren Tan (`@poteto`, SpaceX/xAI Grok Bot)** 与 **Thariq Shihipar (`@trq212`, OpenAI Codex / 原 Claude Code)** 的 AI 工程方法论，专为五大主流 AI 编程平台打造的**“工作前必读前哨规则 + 按需渐进式技能包”**。

---

## 为什么采用“双层架构”？

在现代 AI Agent 平台中，单独安装一个 `SKILL.md` 是**按需触发（Progressive Disclosure）**的，AI 平时只看到两行简介，随手接任务时未必每次主动加载；但如果把几百行工作流全塞进常驻 `AGENTS.md`，超过 400 行后模型遵循率会从 **94% 暴跌至 71%** 并持续消耗上下文 Token。

本套件采用最佳实践的**双层联动设计**：
1. **第一层：工作前必读前哨铁律（仅 10 余行，`< 350 Tokens`）**
   - 挂载到各平台的常驻入口（`AGENTS.md` / `CLAUDE.md` / `always_on` Rule），每次新开会话 **100% 自动前置读取**。
   - 强制规定**开工前先 `Restate` 复述目标与边界、低信息熵需求先追问或给术语对照表、灰盒核心原型优先、实证排错**，并在匹配复杂场景时**强制先激活并读取 `craft-workflow` 技能**。
2. **第二层：标准跨平台技能包 `skills/craft-workflow/`**
   - `SKILL.md`：五大阶段完整执行协议。
   - `references/interactive-tuning-and-bible.md`：`/human` 参数分离目录、开发态实时调参滑块面板（Debug UI）、单文件交互式 `HTML` 工作台与项目圣经（Project Bible）模板。
   - `references/deterministic-garden-audit.md`：纠错倒金字塔下沉清单（架构 > 类型/Lint > 自动测试 > 文字规则）与过时规则三步大扫除 SOP。

---

## 五大平台挂载路径一览

| 平台 | 工作前必读（全局常驻规则） | 全局技能目录（`SKILL.md`） |
| :--- | :--- | :--- |
| **OpenAI Codex** | `~/.codex/AGENTS.md` | `~/.codex/skills/craft-workflow/` |
| **Google Antigravity** | `~/.gemini/config/rules/craft-workflow-guard.md` (`always_on`) | `~/.gemini/config/skills/craft-workflow/` |
| **DeepSeek Harness (`dsh`)** | `~/.dsh/AGENTS.md`（或 `$DSH_HOME/AGENTS.md`） | `~/.dsh/skills/craft-workflow/` 及 `~/.agents/skills/craft-workflow/` |
| **Claude Code** | `~/.claude/CLAUDE.md` | `~/.claude/skills/craft-workflow/` |
| **OpenCode** | `~/.config/opencode/AGENTS.md` | `~/.config/opencode/skills/craft-workflow/` |

> **无损安全承诺**：安装脚本通过 `<!-- BEGIN CRAFT-WORKFLOW-GUARD -->` 起止标记块进行幂等注入，**绝不会覆盖或删除**你原有的 `AGENTS.md` / `CLAUDE.md` 自定义规则。

---

## 快速安装与卸载（支持 Git 一键采用）

### 通过 Git 克隆并一键全局部署

**Windows (PowerShell):**
```powershell
git clone https://github.com/2005lcx/craft-workflow-skill.git
cd craft-workflow-skill
pwsh -ExecutionPolicy Bypass -File .\install.ps1
```

**macOS / Linux / WSL (Bash):**
```bash
git clone https://github.com/2005lcx/craft-workflow-skill.git
cd craft-workflow-skill
chmod +x ./install.sh && ./install.sh
```

> 仓库目录结构 `skills/craft-workflow/SKILL.md` 同时符合开放 Agent Skills 仓库标准，后续只需 `git pull` 并重新运行一次安装脚本即可幂等同步最新版本。

---

### 进阶安装与卸载参数

#### Windows (PowerShell)

```powershell
# 1. 一键全局安装到全部五大平台
pwsh -ExecutionPolicy Bypass -File .\install.ps1

# 2. 仅安装到指定平台（逗号分隔：codex, antigravity, deepseek, claude, opencode）
pwsh -ExecutionPolicy Bypass -File .\install.ps1 -Platforms codex,antigravity,claude

# 3. 仅安装到某个具体项目目录（生成项目级 .agents/skills、.claude/skills 与 AGENTS.md）
pwsh -ExecutionPolicy Bypass -File .\install.ps1 -ProjectPath "D:\my-app"

# 4. 一键干净卸载（自动保留你原有的其他规则内容）
pwsh -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
```

### macOS / Linux / WSL (Bash)

```bash
chmod +x ./install.sh

# 一键全局安装到全部五大平台
./install.sh

# 仅安装到指定平台
./install.sh --platforms codex,antigravity,deepseek,claude,opencode

# 仅安装到某个具体项目目录
./install.sh --project /path/to/my-app

# 一键干净卸载
./install.sh --uninstall
```

---

## 日常触发方式

安装后**新开一个会话**即可自动生效：
- **自动前置生效**：直接用语音或口语倾倒复杂需求，AI 会在工作前自动读取前哨铁律，先复述目标或给你列术语对照表，并在复杂任务中自动加载 `craft-workflow`。
- **显式点名调用**：
  - 在 `Codex` 中可输入 `$craft-workflow`
  - 在 `Claude Code` / `OpenCode` / `DeepSeek Harness` / `Antigravity` 中可直接说 `使用 craft-workflow 技能帮我规划/调优/清理项目规则`（或 `/craft-workflow`）。
