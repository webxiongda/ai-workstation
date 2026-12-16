# AI Workstation Full · 自包含完整版 AI 开发机

> 把一台新 Mac 变成「能直接开工」的 AI 开发机：
> **终端环境 + OpenCode V2 + Orca + Magpie + ECC 精选 + Ponytail + 68 个 Skills + 18 个子代理 + 6 个 MCP + reqflow 业务工作流**。
>
> 不是工具堆叠，而是一套有分层、有门禁、能自测、能回滚的工作方式。
>
> **本版本把五个模块全部内置为源码快照，不再依赖 git submodule；clone 即完整。**

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)](https://www.apple.com/macos/)
[![OpenCode V2](https://img.shields.io/badge/OpenCode-V2-5B67CA)](https://opencode.ai/)
[![Orca](https://img.shields.io/badge/Orca-ADE-FF6B6B)](https://orca.dev/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## 这套东西解决什么问题

| 痛点 | 这套仓库的做法 |
|---|---|
| 新电脑装 AI 工具要折腾一整天 | 一条命令：`./bootstrap.sh --yes` |
| 终端、Agent、模型、工作流各配各的 | 六层分工：入口 → 运行时 → 工程增强 → 编排 → 能力 → 业务工作流 |
| 装完不会用，不知道怎么让 AI 干活 | 15 章指南 + 一个真实需求的完整闭环 |
| 每个人规则不一样，输出质量靠运气 | 统一 `AGENTS.md` + 18 个子代理 + ECC 工程纪律 + Ponytail 编码节制 |
| 需求做完经验留在聊天框 | reqflow 结项蒸馏，稳定知识回到长期 wiki |
| 配置改坏了回不去 | 所有覆盖先备份到 `~/.ai-workstation/backups/<时间戳>/` |

**适合谁：** 想把 AI 真正用进日常开发的工程师、小团队、要带新人的人。

**不适合谁：** 只想装一个聊天客户端的人。这套东西的重点是「工程化的 AI 工作流」，不是「装个 App」。

---

## 一张图看懂

```mermaid
flowchart TB
  subgraph L1[入口层]
    TERM[terminal-setup<br/>Zsh + Starship + eza/bat/fzf]
  end

  subgraph L2[Agent 运行时]
    OC[OpenCode V2]
    RULES[AGENTS.md]
    SKILLS[68 Skills]
    AGENTS[18 子代理]
    MCP[6 MCP]
  end

  subgraph L25[工程增强层]
    ECC[ECC 精选<br/>12 Skills / 10 Agents / 10 Commands]
    PONY[Ponytail<br/>最小改动 / review / audit]
  end

  subgraph L3[编排层]
    ORCA[Orca ADE]
    WT[Worktree 隔离]
    AUTO[Automations]
    MOBILE[手机端 / 远程]
  end

  subgraph L4[能力层]
    MAGPIE[Magpie 模型网关]
    LARK[lark-cli 飞书]
    EGO[ego lite 浏览器]
    CUA[Cua Driver 桌面]
  end

  subgraph L5[工作流层]
    REQ[reqflow]
    G1[G1 需求确认]
    G2[G2 方案确认]
    G3[G3 pre-push]
  end

  TERM --> OC
  OC --> RULES & SKILLS & AGENTS & MCP
  OC --> ECC & PONY
  ORCA --> OC
  ORCA --> WT & AUTO & MOBILE
  OC --> MAGPIE
  OC --> LARK & EGO & CUA
  REQ --> ORCA
  REQ --> G1 & G2 & G3
  REQ --> ECC & PONY
```

**一句话理解分层：**

- **terminal-setup** 是入口：Shell、提示符、现代 CLI、快捷键。
- **OpenCode V2** 是大脑：读规则、加载 Skills、连模型、调工具。
- **ECC 精选** 是工程体系：计划、TDD、审查、验证、ADR、onboarding、AgentShield。
- **Ponytail** 是编码节制：最小完整改动，能删不写、能复用不新建。
- **Orca** 是工作台：给每个任务开 worktree，并行跑多个 Agent。
- **Magpie** 是嘴：把不同模型统一成 OpenAI 兼容接口（本地 `127.0.0.1:3425`）。
- **reqflow** 是纪律：把需求从进入到结项组织成有门禁的闭环。

---

## 仓库里有什么

| 模块 | 来源 | 负责 | 入口 |
|---|---|---|---|
| 控制台 | [terminal-setup](https://github.com/webxiongda/terminal-setup) | Zsh / Starship / eza / bat / fd / rg / fzf / zoxide / lazygit / delta | `modules/terminal-setup` |
| Agent 运行时 | [ai-agent-stack](https://github.com/webxiongda/ai-agent-stack) | OpenCode V2 / 规则 / 68 Skills / 18 子代理 / 6 MCP / 跨 Agent 软链 | `modules/ai-agent-stack` |
| 工程增强 | [ECC](https://github.com/affaan-m/ECC) | 精选 12 Skills / 10 Agents / 10 Commands / AgentShield | `modules/ECC` |
| 编码节制 | [Ponytail](https://github.com/DietrichGebert/ponytail) | 最小改动 / review / audit / debt / task-to-PR | `modules/ponytail` |
| 业务工作流 | [reqflow](https://github.com/webxiongda/reqflow) | 4 层 / 8 阶段 / 4 门禁 / 7 产物 | `modules/reqflow` |

> 五个模块以 **源码快照** 内置在 `modules/`，一次 clone 即可完整使用，不需要 submodule / 额外权限。
> ECC 只内置工程闭环最常用的 12/10/10，避免 328 Skills 的上下文通胀。

---

## 30 分钟快速开始

### 0. 前置

- macOS 14+（Apple Silicon / Intel 都行）
- 至少 10GB 可用磁盘（Orca 安装包约 275MB）
- GitHub 账号（用于克隆本仓库；不需要额外子模块权限）
- Magpie 账号（默认模型网关；也可以换成别的 provider）

### 1. 装 Xcode CLT 和 Homebrew

```bash
xcode-select --install
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### 2. 克隆

```bash
brew install gh
gh auth login

gh repo clone webxiongda/ai-workstation-full
cd ai-workstation-full
```

> 本版本不使用 submodule；`modules/` 里已经是完整源码快照。

### 3. 先预览，再执行

```bash
./bootstrap.sh --dry-run     # 看会装什么，不改系统
./bootstrap.sh --yes         # 全量：终端 + GUI + 配置 + ECC + Ponytail + 工作流
```

只想装其中一层：

```bash
./bootstrap.sh --terminal-only --yes      # 只装终端
./bootstrap.sh --stack-only --yes         # 只装 OpenCode + 规则 + Skills + 工程增强
./bootstrap.sh --integrations-only --yes  # 只装 ECC 精选 + Ponytail
./bootstrap.sh --workflow-only --yes      # 只接 reqflow
./bootstrap.sh --no-gui --yes             # 不装 Magpie / Orca 等 GUI
./bootstrap.sh --config-only --yes        # 只同步配置
```

不想装工程增强：

```bash
./bootstrap.sh --yes --no-ecc --no-ponytail
```

### 4. 验证

```bash
./verify.sh                     # 全量健康检查
./verify.sh --integrations-only # 只查 ECC / Ponytail
./verify.sh --static            # 不依赖已安装 CLI
./scripts/selftest.sh           # 仓库自测（正例 + 反例）
```

看到 `PASS` 且没有 `FAIL` 就说明装好了。`WARN` 通常是可选服务没登录（飞书、GitHub、Magpie）。

装完会有 5 个本地应用：**Orca / Magpie / ego lite / Cua Driver / lark-cli**。各自作用、打开方式和版本自检命令见 [13 · 模块索引](docs/13-模块索引.md) 的「本地应用清单」。

### 5. 开始用

```bash
source ~/.zshrc
cd <任意项目>
opencode
```

第一次进入 OpenCode：

1. 打开 Magpie 并登录，确认 `127.0.0.1:3425` 正常；
2. 在 OpenCode 里 `/connect` 选模型（默认已配 `magpie` provider）；
3. 打开 `~/.config/opencode/AGENTS.local.md` 填个人信息；
4. 新开会话说：「读一下 AGENTS.md，然后告诉我你打算怎么协作」；
5. 试一次 `/ecc-plan` 和 `/ponytail full`，确认工程增强已加载。

---

## 一天怎么用

```mermaid
flowchart LR
  A[早上<br/>orca open] --> B[接需求<br/>reqflow init]
  B --> C[开 worktree<br/>Orca 隔离]
  C --> D[澄清 + 方案<br/>G1 / G2]
  D --> E[实现<br/>TDD + pre-push]
  E --> F[验收<br/>真实证据]
  F --> G[发布 + 结项<br/>蒸馏]
  G --> A
```

| 时段 | 动作 | 工具 |
|---|---|---|
| 早上 | 打开工作台，看昨天留下的任务 | `orca open` |
| 接需求 | 初始化需求工作区，拉上下文 | `reqflow init --hooks` |
| 开工 | 每个需求一个 worktree，互不踩文件 | Orca |
| 澄清 | 产出 `requirements.md`，人确认 G1 | OpenCode + reqflow skill |
| 方案 | 产出 `plan.md`，人确认 G2；先过 Ponytail 阶梯 | `/ecc-plan` + Ponytail |
| 实现 | 先写失败测试，再过 lint / test | `/ecc-tdd` + Ponytail |
| 验收 | 用独立环境的真实证据 | `/ecc-verify` + reqflow `05-verify` |
| 收尾 | 发布、复盘、蒸馏回 wiki | `/ecc-learn` + reqflow `06-release` / `07-closeout` |

详细闭环见 [09 · 组合拳](docs/09-组合拳.md)。

---

## 目录结构

```text
ai-workstation/
├── README.md                 # 你正在看的这份
├── bootstrap.sh              # 统一安装入口（四层编排）
├── verify.sh                 # 四层健康检查
├── AGENTS.md                 # 本仓库的 Agent 协作规则
├── PLAN.md                   # 路线图与当前状态
├── CONTRIBUTING.md           # 怎么改、怎么测
├── lib/
│   └── integrations.sh       # ECC + Ponytail 安装编排
├── modules/                  # 五个内置模块（源码快照）
│   ├── terminal-setup/
│   ├── ai-agent-stack/
│   ├── ECC/
│   ├── ponytail/
│   └── reqflow/
├── payload/
│   ├── skills/reqflow/       # reqflow 桥接 Skill
│   └── integrations/ecc/     # ECC 精选清单 / 纪律 / 说明
├── scripts/
│   ├── selftest.sh           # 仓库自测（正例 + 反例）
│   ├── check-secrets.sh      # 凭据扫描
│   ├── install-integrations.py # OpenCode V2 适配器
│   └── security-scan.sh      # AgentShield 包装
├── docs/                     # 15 章指南（含索引）
└── .github/workflows/ci.yml  # CI：shellcheck + selftest
```

---

## 指南目录

| 章节 | 你会学到 |
|---|---|
| [00 全景](docs/00-全景.md) | 为什么分六层，每层边界在哪 |
| [01 快速开始](docs/01-快速开始.md) | 从开箱到第一个需求，30 分钟 |
| [02 控制台](docs/02-控制台.md) | terminal-setup 装什么、快捷键、回滚 |
| [03 Magpie](docs/03-Magpie.md) | 模型网关、端口、provider、成本控制 |
| [04 OpenCode](docs/04-OpenCode.md) | 配置层级、TUI、service、子代理 |
| [05 规则与子代理](docs/05-规则与子代理.md) | `AGENTS.md` 怎么写、18 个代理怎么用 |
| [06 Skills 与 MCP](docs/06-Skills与MCP.md) | 68 + 12 个 Skills、6 个 MCP、安全边界 |
| [07 Orca](docs/07-Orca.md) | worktree、并行 Agent、Automations、手机端 |
| [08 reqflow 工作流](docs/08-reqflow工作流.md) | 4 层 / 8 阶段 / 4 门禁 / 7 产物 |
| [09 组合拳](docs/09-组合拳.md) | 一个真实需求从 PRD 到上线的完整闭环 |
| [10 日常维护](docs/10-日常维护.md) | 升级、备份、日志、磁盘、卸载 |
| [11 排错](docs/11-排错.md) | 常见问题的症状 / 原因 / 修法 |
| [12 30 天上手计划](docs/12-30天上手计划.md) | 每周目标、验收标准、复盘节奏 |
| [13 模块索引](docs/13-模块索引.md) | 上游文档、文件地图、命令速查 |
| [14 ECC + Ponytail 最佳方案](docs/14-ECC-Ponytail-最佳方案.md) | 为什么精选而不是全量、12/10/10 选型、与 reqflow 的映射、分阶段路线 |

---

## 最常用的 12 条命令

```bash
opencode                          # 打开 TUI
opencode run "解释这个仓库"         # 一次性执行
opencode models                   # 看模型
opencode mcp list                 # 看 MCP 状态
opencode service status           # 看后台服务

orca open                         # 打开 Orca
orca status                       # 看运行时
orca automations list             # 看定时任务

reqflow list                      # 看 4 层 / 8 阶段 / 4 门禁
reqflow status                    # 看当前需求进度
./verify.sh                       # 全量健康检查
./scripts/selftest.sh             # 仓库自测
```

OpenCode 里的工程增强：

```text
/ecc-plan   /ecc-tdd   /ecc-review   /ecc-security   /ecc-verify
/ecc-build-fix   /ecc-refactor   /ecc-e2e   /ecc-learn   /ecc-security-scan
/ponytail   /ponytail-review   /ponytail-audit
```

---

## 自测报告

```text
自测：bash scripts/selftest.sh
结果：PASS 59 / FAIL 0 / SKIP 0

自测：./verify.sh（本机已装 OpenCode / Orca / Magpie / ECC / Ponytail / reqflow）
结果：PASS 28 / WARN 0 / FAIL 0

覆盖：
  正例：脚本语法、帮助、dry-run 不写入、workflow-only 安装、ECC + Ponytail 安装、verify 分层
  反例：空 HOME 的 verify 必须失败、伪造 GitHub Token 必须被检出、AgentShield 包装参数
  边界：README 文档链接、个人路径 / 凭据扫描、内置模块缺失时给出明确报错
未验证：真实 GUI 安装（Magpie / Orca / ego / Cua）与 Magpie 登录，需要桌面环境手动确认
```

> 注：`verify.sh` 的 PASS 数会随本机已安装的可选组件浮动；上面是本机全量安装后的实际结果。

> 本仓库的验收标准：`./scripts/selftest.sh` 退出码 0，且 `./verify.sh` 没有 `FAIL`。

---

## 安全边界

- **仓库默认 private**：包含个人工作流与内部工具说明，不公开。
- **零凭据**：没有密码、Token、私钥；`scripts/check-secrets.sh` 提交前扫描。
- **先备份再覆盖**：配置写入前备份到 `~/.ai-workstation/backups/<时间戳>/`。
- **个人偏好隔离**：`AGENTS.local.md` 权限 600，不提交；账号 / 服务器只放这里。
- **可回滚**：终端配置有 `*.bak.*`；AI 配置有 `~/.ai-workstation/backups/`；模块是独立快照目录。
- **不碰生产**：只做本机配置，不连接生产库、不部署线上服务。

---

## 想改成公开仓库？

本版本已经把全部模块内置，公开前只需要：

```bash
./scripts/check-secrets.sh .
./scripts/selftest.sh
```

确认没有个人路径 / 凭据后，把 GitHub 仓库可见性改为 public 即可。

---

## 致谢与许可

- [terminal-setup](https://github.com/webxiongda/terminal-setup) · MIT
- [ai-agent-stack](https://github.com/webxiongda/ai-agent-stack) · MIT
- [ECC](https://github.com/affaan-m/ECC) · MIT（精选适配）
- [Ponytail](https://github.com/DietrichGebert/ponytail) · MIT
- [reqflow](https://github.com/webxiongda/reqflow) · MIT

本仓库代码 MIT。`modules/` 内第三方内容归各自作者所有，许可见 `modules/*/LICENSE` 与 `THIRD_PARTY_NOTICES.md`。
