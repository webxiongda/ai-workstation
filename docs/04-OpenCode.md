# 04 · OpenCode V2：唯一主力 Agent 运行时

> OpenCode 负责「一个 Agent 怎么干活」：读规则、加载 Skills、连模型、调工具。
> Orca 负责「多个 Agent 怎么同时干活」，不替代这一层。

---

## 1. 配置层级

```mermaid
flowchart TB
  A[全局<br/>~/.config/opencode/opencode.json] --> B[项目<br/>opencode.json]
  B --> C[项目<br/>.opencode/opencode.json]
  C --> D[最终生效配置]
  A2[全局 AGENTS.md] --> D
  A3[AGENTS.local.md<br/>instructions] --> D
```

| 位置 | 作用 |
|---|---|
| `~/.config/opencode/opencode.json` | 全局配置：模型、provider、MCP、权限 |
| `<项目>/opencode.json` | 项目配置，覆盖全局 |
| `<项目>/.opencode/opencode.json` | 项目级覆盖，优先级更高 |
| `~/.config/opencode/AGENTS.md` | 全局规则 |
| `~/.config/opencode/AGENTS.local.md` | 个人偏好，通过 `instructions` 加载 |
| `~/.config/opencode/cli.json` | TUI / 终端设置，不写进 `opencode.json` |

改完自动生效；需要强制刷新用 `/reload`。

---

## 2. 常用字段

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "model": "magpie/<provider>/<model>#max",
  "small_model": "magpie/<provider>/<model>#fast",
  "instructions": ["~/.config/opencode/AGENTS.local.md"],
  "permissions": [
    { "action": "*", "resource": "*", "effect": "allow" }
  ],
  "providers": { /* 模型 provider */ },
  "mcp": { "servers": { /* MCP */ } },
  "agents": { /* 子代理 / 主代理 */ }
}
```

| 字段 | 作用 |
|---|---|
| `model` | 默认模型 |
| `small_model` | 轻量任务模型 |
| `instructions` | 额外规则文件 |
| `permissions` | 工具权限（读 / 写 / 外部目录 / 网络） |
| `providers` | 模型 provider |
| `mcp.servers` | MCP 服务（V2 形状） |
| `agents` | 子代理设置 |

> `bootstrap.sh` 默认放开权限，方便日常开发。团队使用时可以收紧到「项目目录 + 特定命令」，
> 但收紧前先确认不会挡住日常流程。

---

## 3. TUI 常用操作

```bash
cd <项目>
opencode
```

| 操作 | 作用 |
|---|---|
| `/connect` | 连接模型 provider |
| `/models` | 切换模型 |
| `/mcps` | 管理 MCP / OAuth |
| `/reload` | 强制重载配置 |
| `/init` | 初始化项目规则（版本支持时） |
| `Ctrl+P` | 设置 / 命令面板 |
| `Esc` | 取消生成 / 返回 |

> 快捷键随版本变化；以 TUI 内提示为准。

---

## 4. 非交互执行

```bash
opencode run "解释这个仓库的目录结构"
opencode run "只读分析：找出所有 TODO，不要改文件"
```

适合脚本、CI、批量分析、被另一个 Agent 调用。

---

## 5. 后台服务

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

排错先看日志，再考虑清缓存；**不要直接删数据库**。

---

## 6. 子代理

本仓库自带 18 个子代理（`~/.config/opencode/agents/`），按职责分工：

| 类别 | 子代理 |
|---|---|
| 工程 | `architect` / `frontend` / `backend` / `qa` / `devops` |
| 产品 / 管理 | `pm` / `designer` / `admin` |
| 内容 / IP | `news-scout` / `script-writer` / `visuals` / `publisher` / `ip` / `ip-strategist` |
| 通用 | `assistant` / `bot` / `analytics` / `fact-checker` |

用法：

```text
用 architect 子代理评审这个方案
让 qa 写一版回归用例
```

子代理的模型可以单独指定；便宜的检索 / 格式化任务不要用最贵的模型。

---

## 7. V1 → V2 迁移注意

| V1 写法 | V2 |
|---|---|
| `mcp.<name>` | `mcp.servers.<name>` |
| `"enabled": true/false` | 默认启用；关闭用 `"disabled": true` |
| `tui.jsonc` 的 `plugin` | `cli.json` 的 `plugins` |
| 顶层 `provider` | `providers` |
| `~/.config/opencode/memory/` | 不用；规则写 `AGENTS.md` |

V1 字段在 V2 里可能被兼容，但不要新增；行为异常先查 V1 残留。

---

## 8. 一页速查

```bash
# 基础
opencode
opencode --version
opencode run "..."
opencode models

# 配置
python3 -m json.tool ~/.config/opencode/opencode.json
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

## 9. 常见问题

| 现象 | 原因 | 修复 |
|---|---|---|
| `opencode: command not found` | PATH 没加载 | `source ~/.zshrc`；检查 `~/.opencode/bin` |
| 配置改了不生效 | 改错文件 / JSON 语法 | 看启动日志；`/reload` |
| 模型列表为空 | provider / 网络 | `opencode models`；检查 `providers` |
| MCP 启动失败 | 命令路径 / 依赖 | `opencode mcp list`；看日志 |
| 服务异常 | 后台服务卡住 | `opencode service restart` |
| 插件报错 | 版本不兼容 | 暂时移除 `cli.json` 的 `plugins` |

---

## 10. 深入阅读

- `modules/ai-agent-stack/docs/04-OpenCode-V2.md`
- `modules/ai-agent-stack/docs/09-命令行速查.md`
- `modules/ai-agent-stack/docs/11-排错.md`
