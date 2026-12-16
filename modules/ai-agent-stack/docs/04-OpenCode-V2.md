# 04 · OpenCode V2：配置、TUI 与日常命令

> OpenCode 是这套体系的唯一主力 Agent 运行时。这一章讲清楚它的配置层级、常用命令和排错入口。

---

## 1. 安装与版本

```bash
curl -fsSL https://opencode.ai/v2/install | bash
# 或
brew install anomalyco/tap/opencode-v2

opencode --version   # 应为 v2.x
```

安装器默认装到 `~/.opencode/bin`，并把 PATH 写进 shell 配置。本仓库用 `--no-modify-path`，统一由 `~/.config/ai-agent-stack/ai-stack.zsh` 管理 PATH。

检查是否有多份旧版本：

```bash
which -a opencode
```

如果第一份是 V1，调整 PATH 顺序，或删掉旧软链。

---

## 2. 配置层级

```mermaid
flowchart TB
  A[全局<br/>~/.config/opencode/opencode.json] --> B[项目<br/>opencode.json]
  B --> C[项目<br/>.opencode/opencode.json]
  C --> D[最终生效配置]
  A2[全局 AGENTS.md] --> D
  A3[AGENTS.local.md<br/>instructions] --> D
```

- 全局配置：`~/.config/opencode/opencode.json(c)`
- 项目配置：项目根 `opencode.json(c)` 或 `.opencode/opencode.json(c)`
- 合并顺序：全局 → 项目直接配置 → 项目 `.opencode` 配置；后者覆盖前者。
- 配置改完**自动生效**，不用重启；需要强制刷新用 `/reload`。

### CLI 设置

终端 / TUI 设置单独放 `~/.config/opencode/cli.json`：

```json
{
  "$schema": "https://opencode.ai/v2/cli.json",
  "attention": { "notifications": true, "sound": true }
}
```

不要把这些写进 `opencode.json`。

---

## 3. 常用配置字段

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "model": "magpie/<provider>/<model>#max",
  "small_model": "magpie/<provider>/<model>#max",
  "instructions": ["~/.config/opencode/AGENTS.local.md"],
  "permissions": [
    { "action": "*", "resource": "*", "effect": "allow" }
  ],
  "providers": { /* 模型 provider */ },
  "mcp": { "servers": { /* MCP */ } },
  "agents": { /* 子代理 / 主代理设置 */ }
}
```

| 字段 | 作用 |
|---|---|
| `model` | 默认模型 |
| `small_model` | 轻量任务模型 |
| `instructions` | 额外加载的规则文件（本仓库放个人偏好） |
| `permissions` | 工具权限（读 / 写 / 外部目录 / 网络） |
| `providers` | 自定义模型 provider |
| `mcp.servers` | MCP 服务 |
| `agents` | 内置 / 自定义代理 |

### 权限

本仓库默认放开：

```jsonc
"permissions": [
  { "action": "*", "resource": "*", "effect": "allow" },
  { "action": "external_directory", "resource": "*", "effect": "allow" }
]
```

这意味着 Agent 可以读写工作区外的文件。团队使用时可以收紧成只允许项目目录 + 特定命令；收紧前先确认不会挡住日常流程。

---

## 4. 规则加载

OpenCode 会自动读取全局 `~/.config/opencode/AGENTS.md`，再通过 `instructions` 加载 `AGENTS.local.md`。

项目级规则：

- 项目根 `AGENTS.md`
- 或 `.opencode/AGENTS.md`

优先级：项目级覆盖全局；`AGENTS.local.md` 只放个人偏好，不覆盖团队规则。

> 其他 Agent（Claude / Codex / Gemini / Grok / CommandCode / Kiro / Copilot）的规则文件由 `bootstrap.sh` 软链到同一份 `AGENTS.md`，见 [05 · 规则与子代理](05-规则与子代理.md)。

---

## 5. TUI 常用操作

启动：

```bash
cd <项目>
opencode
```

常用：

| 操作 | 作用 |
|---|---|
| `/connect` | 连接模型 provider |
| `/models` | 切换模型 |
| `/mcps` | 管理 MCP / OAuth 登录 |
| `/reload` | 强制重载配置 |
| `/init` | 初始化项目规则（如果版本支持） |
| `Ctrl+P` | 打开设置 / 命令面板 |
| `Esc` | 取消当前生成 / 返回 |

> 具体快捷键随版本变化；以 TUI 内提示为准，不要死记。

---

## 6. 非交互执行

```bash
opencode run "解释这个仓库的目录结构"
opencode run "只读分析：找出所有 TODO，不要改文件"
```

适合：

- 写进脚本 / CI；
- 批量分析；
- 让另一个 Agent 调用。

注意：`run` 也会加载全局规则和项目配置；需要隔离时用 `--standalone` 或项目级配置。

---

## 7. 后台服务

OpenCode 使用共享后台服务管理会话、配置、插件、权限。

```bash
opencode service status
opencode service restart
```

判断问题在哪一层：

```bash
opencode service status
opencode api get /api/info
opencode --standalone     # 私有服务，隔离共享服务问题
```

日志：

```text
~/.local/share/opencode/log/opencode.log
```

- `role=cli`：客户端启动
- `role=server`：会话 / provider / 插件 / 工具

排错时先看日志，再考虑删缓存；**不要直接删数据库**。

---

## 8. 插件（可选）

插件可以扩展 TUI / 工具 / 事件。本仓库默认不安装插件，避免把个人环境带进团队模板。

如果你用 Orca，可以安装 Orca 的状态插件（在 Orca 的 OpenCode 集成里按提示操作），它会把 Agent 状态同步到 Orca。

插件配置在 `cli.json` 的 `plugins` 数组：

```json
{
  "plugins": ["file:///path/to/plugin.js"]
}
```

插件路径是机器相关的，不建议写进团队共享配置。

---

## 9. V1 → V2 迁移注意

| V1 写法 | V2 |
|---|---|
| `mcp.<name>` | `mcp.servers.<name>` |
| `"enabled": true/false` | 默认启用；关闭用 `"disabled": true` |
| `tui.jsonc` 的 `plugin` | `cli.json` 的 `plugins` |
| 顶层 `provider` | `providers` |
| `~/.config/opencode/memory/` | 不用；规则写 `AGENTS.md` |

V1 的配置字段在 V2 里可能被兼容，但不要新增；遇到行为异常先检查是否有 V1 残留。

---

## 10. 一页速查

```bash
# 基础
opencode
opencode --version
opencode run "..."
opencode models

# 配置
cat ~/.config/opencode/opencode.json | python3 -m json.tool
opencode mcp list
opencode service status

# 排错
opencode --standalone
opencode api get /api/info
tail -100 ~/.local/share/opencode/log/opencode.log

# 远程 / 配对
opencode pair
```

---

## 11. 常见问题

| 现象 | 原因 | 修复 |
|---|---|---|
| `opencode: command not found` | PATH 没加载 | `source ~/.zshrc`；检查 `~/.opencode/bin` |
| 配置改了不生效 | 改错文件 / JSON 语法错 | 看启动日志；`/reload` |
| 模型列表为空 | provider 配置 / 网络 | `opencode models`；检查 `providers` |
| MCP 启动失败 | 命令路径 / 依赖缺失 | `opencode mcp list`；看日志 |
| 服务异常 | 后台服务卡住 | `opencode service restart` |
| 插件报错 | 版本不兼容 | 暂时移除 `cli.json` 的 `plugins` |
| 会话打不开 | 数据库 / 服务问题 | 先备份 `~/.local/share/opencode`，再排查 |

更多见 [11 · 排错](11-排错.md)。
