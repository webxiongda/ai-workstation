# 08 · Orca：多智能体编排与并行工作台

> OpenCode 负责“一个 Agent 怎么干活”，Orca 负责“多个 Agent 怎么同时干活、在哪儿干、结果怎么审”。

---

## 1. Orca 是什么

Orca 是一个 **Agent Development Environment（ADE）**：

- 给每个任务开独立 worktree，互不踩文件；
- 同时跑多个 Agent（OpenCode / Claude Code / Codex / Grok / Gemini / Kiro…）；
- 内置终端、文件树、diff、浏览器、任务面板；
- Bots 可以从 Slack / Linear / GitHub / 邮件接任务；
- Automations 定时跑任务；
- 手机端接收通知、继续工作。

**和 OpenCode 的分工：**

| 事情 | OpenCode | Orca |
|---|---|---|
| 读规则 / Skills / MCP | ✅ | ❌（它调用 OpenCode） |
| 单个任务实现 | ✅ | ✅（作为宿主） |
| worktree 隔离 | ❌ | ✅ |
| 多 Agent 并行 | 有限 | ✅ |
| 手机端 / 远程 | 有限 | ✅ |
| 定时任务 | ❌ | ✅ |

---

## 2. 安装

`bootstrap.sh --full` 会从 GitHub Release 下载 DMG 并安装。也可以手动：

```bash
open https://orca.dev/download
```

安装后打开，按引导：

1. 允许必要权限（终端、文件、通知）；
2. 选择工作目录 / 仓库；
3. 选择 Agent：OpenCode；
4. 登录 Orca 账号（可选，手机端需要）。

验证：

```bash
orca status
```

预期看到 `runtimeState: ready`、`runtimeReachable: true`。

---

## 3. 核心概念

```mermaid
flowchart TB
  W[Workspace] --> T1[Task / Tab]
  W --> T2[Task / Tab]
  T1 --> WT1[Worktree 1]
  T2 --> WT2[Worktree 2]
  WT1 --> A1[Agent: OpenCode]
  WT2 --> A2[Agent: OpenCode]
  A1 --> R1[Review / Diff]
  A2 --> R2[Review / Diff]
```

| 概念 | 说明 |
|---|---|
| Workspace | 一个项目 / 工作区，可以包含多个仓库 |
| Worktree | 从主仓库切出的独立目录，Agent 在这里改代码 |
| Agent | 跑在 worktree 里的 CLI（OpenCode / Claude Code / Codex…） |
| Bot | 从 Slack / Linear / GitHub 接任务的自动化角色 |
| Automation | 定时 / 触发式任务 |
| Review | 查看 diff、留评论、让 Agent 修 |

---


---

## 4. 推荐：创建一个「AI 办公环境」总工作区

如果你想把 `ai-agent-stack` 和后续的文档 / 素材 / 其他仓库放在同一个 Orca 工作区里，推荐用 **文件夹工作区 + 子项目** 的结构：

```bash
# 1. 建总目录
mkdir -p ~/Desktop/AI办公环境
cd ~/Desktop/ai-agent-stack

# 2. 注册文件夹工作区
orca repo add --path "$HOME/Desktop/AI办公环境" --kind folder --json

# 3. 注册 ai-agent-stack 仓库
orca repo add --path "$HOME/Desktop/ai-agent-stack" --json

# 4. 把仓库挂到总工作区下
orca worktree set \
  --worktree "path:$HOME/Desktop/ai-agent-stack" \
  --parent-worktree "path:$HOME/Desktop/AI办公环境" \
  --json

# 5. 确认父子关系
orca worktree ps --json
```

预期：

- `AI办公环境` 是父工作区；
- `ai-agent-stack` 的 `parentWorktreeId` 指向它；
- 父工作区的 `childWorktreeIds` 包含 `ai-agent-stack`。

> 当前 Orca 版本里 `--parent-worktree folder:<id>` 可能报 `LINEAGE_PARENT_NOT_FOUND`；
> 用 `--parent-worktree "path:$HOME/Desktop/AI办公环境"` 更稳。

### 工作区里放什么

```text
AI办公环境/
├── README.md
├── PLAN.md
├── AGENTS.md              # 项目级规则：这里只放文档 / 计划 / 素材
├── 01-环境配置/
├── 02-工作流与模板/
├── 03-团队与培训/
├── 04-素材与截图/
├── 99-归档/
└── projects/              # 后续仓库
```

- 文档 / 计划 / 素材 → 总工作区；
- 安装脚本 / 规则 / Skills / 教程 → `ai-agent-stack`；
- 新仓库 → `projects/`，再用 `orca repo add` + `--parent-worktree path:...` 挂进来。

## 5. 第一次配置

### 4.1 把 OpenCode 设为默认 Agent

Orca 支持多种 Agent。团队统一用 OpenCode：

1. 打开 Orca 设置；
2. 找到 Agent / Terminal 相关设置；
3. 默认 Agent 选 `opencode`；
4. 确认 OpenCode 在 Orca 的 PATH 里：在 Orca 内置终端执行 `which opencode`。

如果找不到，通常是 GUI 启动没继承 shell PATH：

```bash
# 在 Orca 终端里确认
echo $PATH
which opencode
```

可以把 `~/.local/bin` / `~/.opencode/bin` 加进 Orca 的 shell 配置，或用绝对路径。

### 4.2 添加仓库

推荐把项目放在统一目录：

```text
~/Desktop/GitHub项目/
├── repo-a
├── repo-b
└── repo-c
```

Orca 可以添加单个仓库，也可以添加父目录（多仓库工作区）。

### 4.3 新建任务

1. 选仓库 / 工作区；
2. 新建 Worktree；
3. 选 Agent（OpenCode）；
4. 写任务说明（目标、约束、验收标准）；
5. 启动。

---

## 6. 推荐工作流

### 5.1 一个任务一个 worktree

```text
main
├── wt/feat-login       ← Agent A：实现登录
├── wt/fix-payment      ← Agent B：修支付 bug
└── wt/docs-update      ← Agent C：更新文档
```

好处：

- 文件不冲突；
- diff 独立可审；
- 失败的 worktree 可以直接丢弃；
- 可以并行跑多个任务。

### 5.2 主 Agent 集成

```mermaid
sequenceDiagram
  participant U as 你
  participant O as Orca
  participant W1 as Worker A
  participant W2 as Worker B

  U->>O: 拆任务（每个任务一个 worktree）
  O->>W1: 启动 Agent A
  O->>W2: 启动 Agent B
  W1-->>O: diff + 自测
  W2-->>O: diff + 自测
  O-->>U: 通知
  U->>O: Review / 合并
  U->>O: 让主 Agent 集成 + 全量测试
```

**规则：**

- 一个文件同一时间只让一个 Agent 改；
- 每个 worker 只做一件可验收的事；
- 主 Agent 负责最后的集成测试，不能只看 worker 的报告。

### 5.3 Review

Orca 的 diff 视图可以：

- 逐行看改动；
- 留评论，发回给 Agent；
- 只让 Agent 改指定文件；
- 对比多个 worktree。

Review 时重点看：

- 是否只改了任务范围；
- 是否有测试 / 证据；
- 是否引入凭据 / 危险命令；
- 是否破坏向后兼容。

---

## 7. 常用 CLI

```bash
orca open                # 启动 Orca 并等待 runtime
orca status              # 运行时状态
orca automations list    # 自动化任务
orca worktree list       # worktree 列表
orca agent-context       # 给 Agent 的机器可读命令 schema
orca serve               # headless runtime
orca diagnostics memory  # 内存快照
```

更多命令：

```bash
orca --help
orca <command> --help
```

---

## 8. Bots 与 Automations

### 7.1 Bots

Orca Bots 可以从 Slack / Linear / GitHub / Gmail / Google Calendar / Sentry / Vercel / Notion / Webhook 接任务。

适合：

- GitHub issue → 自动开 worktree 修复；
- Linear ticket → 自动实现 + PR；
- Slack 消息 → 快速查代码 / 改文案；
- Sentry 告警 → 自动定位。

### 7.2 Automations

```bash
orca automations list
```

示例：

- 每天 9:00 抓 AI 博主更新；
- 每周一升级依赖；
- 每晚跑 flaky test；
- PR 打开后自动 review。

建议：

- 自动化任务也要写清验收标准；
- 定时任务失败要有通知；
- 不要让自动化直接改生产分支。

---

## 9. 手机端 / 远程

Orca 有 iOS / Android 客户端：

- 接收 Agent 完成通知；
- 在手机上回复 / 继续；
- 查看 worktree / diff。

前提：

- Orca 在主机上运行；
- 手机与主机配对；
- 网络可达（Orca 的 relay 或自建远程）。

---

## 10. 数据与备份

Orca 数据在 `~/.orca/`：

| 路径 | 内容 |
|---|---|
| `~/.orca/bots/` | Bot 配置 |
| `~/.orca/db-backups/` | 数据库备份 |
| `~/.orca/agent-hooks/` | Agent hooks |
| `~/.orca/*.json` | 运行时 / 清理状态 |

升级 Orca 前建议：

```bash
cp -R ~/.orca ~/.orca.backup-$(date +%Y%m%d)
```

---

## 11. 排错

| 现象 | 原因 | 修复 |
|---|---|---|
| `orca status` 不通 | Orca 没启动 / runtime 没就绪 | 打开 Orca，等状态 ready |
| 终端里找不到 `opencode` | GUI PATH 不含 `~/.local/bin` | 在 Orca 设置里补 PATH，或用绝对路径 |
| worktree 创建失败 | 仓库有未提交改动 / 权限 | 先 commit / stash；检查目录权限 |
| Agent 不遵守规则 | 没走 OpenCode / 规则没加载 | 确认 Agent 是 OpenCode，`/reload` |
| 手机收不到通知 | 未配对 / 网络 | 重新配对，检查 relay |
| 升级后打不开 | 缓存 / 数据迁移 | 备份 `~/.orca`，重启；必要时回滚版本 |
| 自动化不触发 | 时间 / 时区 / 权限 | `orca automations list` 看 next run |

---

## 12. 一页速查

```bash
orca open
orca status
orca automations list
orca worktree list
orca agent-context
```

**记住：Orca 是工作台，不是第二个规则源。规则、Skills、MCP 全部以 OpenCode 为准。**
