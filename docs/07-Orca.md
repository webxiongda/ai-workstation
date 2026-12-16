# 07 · Orca：多智能体编排与并行工作台

> OpenCode 负责「一个 Agent 怎么干活」，Orca 负责「多个 Agent 怎么同时干活、在哪儿干、结果怎么审」。

---

## 1. Orca 是什么

Orca 是一个 **Agent Development Environment（ADE）**：

- 给每个任务开独立 worktree，互不踩文件；
- 同时跑多个 Agent（OpenCode / Claude Code / Codex / Grok / Gemini / Kiro…）；
- 内置终端、文件树、diff、浏览器、任务面板；
- Bots 可以从 Slack / Linear / GitHub / 邮件接任务；
- Automations 定时跑任务；
- 手机端接收通知、继续工作。

| 事情 | OpenCode | Orca |
|---|---|---|
| 读规则 / Skills / MCP | ✅ | ❌（它调用 OpenCode） |
| 单个任务实现 | ✅ | ✅（作为宿主） |
| worktree 隔离 | ❌ | ✅ |
| 多 Agent 并行 | 有限 | ✅ |
| 手机端 / 远程 | 有限 | ✅ |
| 定时任务 | ❌ | ✅ |

---

## 2. 安装与验证

```bash
# bootstrap.sh 会从 GitHub Release 下载 DMG
./bootstrap.sh --yes

# 或手动
open https://orca.dev/download
```

验证：

```bash
orca status
```

预期：`runtimeState: ready`、`runtimeReachable: true`。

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
| Workspace | 一个项目 / 工作区，可包含多个仓库 |
| Worktree | 从主仓库切出的独立目录 |
| Agent | 跑在 worktree 里的 CLI（OpenCode 等） |
| Bot | 从 Slack / Linear / GitHub 接任务的自动化角色 |
| Automation | 定时 / 触发式任务 |
| Review | 查看 diff、留评论、让 Agent 修 |

---

## 4. 推荐：一个「AI 办公环境」总工作区

```bash
mkdir -p ~/Desktop/AI办公环境
cd ~/Desktop/ai-workstation-full

orca repo add --path "$HOME/Desktop/AI办公环境" --kind folder --json
orca repo add --path "$HOME/Desktop/ai-workstation" --json

orca worktree set \
  --worktree "path:$HOME/Desktop/ai-workstation" \
  --parent-worktree "path:$HOME/Desktop/AI办公环境" \
  --json

orca worktree ps --json
```

结构：

```text
AI办公环境/
├── README.md
├── PLAN.md
├── AGENTS.md
├── 01-环境配置/
├── 02-工作流与模板/
├── 03-团队与培训/
├── 04-素材与截图/
├── 99-归档/
└── projects/
```

> 当前版本里 `--parent-worktree folder:<id>` 可能报 `LINEAGE_PARENT_NOT_FOUND`；
> 用 `--parent-worktree "path:..."` 更稳。

---

## 5. 第一次配置

1. 打开 Orca 设置；
2. Agent / Terminal 里把默认 Agent 设为 `opencode`；
3. 在 Orca 内置终端确认：

```bash
which opencode
opencode --version
```

如果找不到，通常是 GUI 没继承 shell PATH：

```bash
echo $PATH
# 把 ~/.local/bin / ~/.opencode/bin 加进 Orca 的 shell 配置
```

---

## 6. 一个任务一个 worktree

```text
main
├── wt/feat-login       ← Agent A：实现登录
├── wt/fix-payment      ← Agent B：修支付 bug
└── wt/docs-update      ← Agent C：更新文档
```

好处：

- 文件不冲突；
- diff 独立可审；
- 失败的 worktree 可直接丢弃；
- 可并行跑多个任务。

---

## 7. 主 Agent 集成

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

---

## 8. Review 看什么

- 是否只改了任务范围；
- 是否有测试 / 证据；
- 是否引入凭据 / 危险命令；
- 是否破坏向后兼容；
- 是否需要更新文档 / 规则。

---

## 9. 常用 CLI

```bash
orca open                # 启动 Orca 并等待 runtime
orca status              # 运行时状态
orca automations list    # 自动化任务
orca worktree list       # worktree 列表
orca agent-context       # 给 Agent 的机器可读命令 schema
orca serve               # headless runtime
orca diagnostics memory  # 内存快照
```

更多：

```bash
orca --help
orca <command> --help
```

---

## 10. 常见问题

| 现象 | 原因 | 修复 |
|---|---|---|
| `orca status` 不是 ready | runtime 没启动 | 打开 Orca；`orca open` |
| Orca 终端找不到 opencode | PATH 没继承 | 在 Orca shell 配置里加 PATH |
| worktree 创建失败 | 仓库有未提交改动 / 分支冲突 | 先 commit / stash；换分支名 |
| Agent 之间踩文件 | 没按 worktree 隔离 | 一个任务一个 worktree |
| 手机端收不到通知 | 没登录 / 通知权限 | 登录 Orca；检查系统通知 |

---

## 11. 深入阅读

- `modules/ai-agent-stack/docs/08-Orca.md`
- `modules/ai-agent-stack/docs/12-团队推广.md`
