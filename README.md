# AI Workstation · 一套 AI 开发环境

> 换电脑时的「整机搬家」仓库：旧 Mac 上 `./export.sh` 一键备份，新 Mac 上 `./bootstrap.sh --yes` 一键导入。
>
> **软件清单 + 终端 / dotfiles + VSCode / OpenIDEA + 全局规则 + 全部本地 Skills + 子代理 + OpenCode V2 / Orca / Magpie + ECC 精选 + Ponytail 工作流**，全在这一个仓库里；clone 即完整，不依赖任何子仓库。
>
> 有分层、有门禁、能自测、能回滚；仓库公开，个人信息走本机 `private.tsv` 占位符，不入库。

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)](https://www.apple.com/macos/)
[![OpenCode V2](https://img.shields.io/badge/OpenCode-V2-5B67CA)](https://opencode.ai/)
[![Orca](https://img.shields.io/badge/Orca-ADE-FF6B6B)](https://orca.dev/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## 这套东西解决什么问题

| 痛点 | 这套仓库的做法 |
|---|---|
| 新电脑装软件、配终端、配 IDE、配 AI 要折腾一整天 | 一条命令：`./bootstrap.sh --yes` |
| 本机配置改了，下次换机就丢 | 一条命令备份回仓库：`./export.sh`，再 `git push` |
| 本地 Skills、全局规则只在这台机器上 | `modules/ai-profile` 备份全部 Skills / 规则 / 子代理，换机原样还原 |
| 终端、Agent、模型、工作流各配各的 | 五层分工：软件与能力 → 控制台 → Agent 运行时 → 工程增强 → 个人配置 |
| 装完不会用，不知道怎么让 AI 干活 | 16 章指南 + 一个真实需求的完整闭环 |
| 每个人规则不一样，输出质量靠运气 | 统一 `AGENTS.md` + 18 个子代理 + ECC 工程纪律 + Ponytail 编码节制 |
| 需求做完经验留在聊天框 | `/ecc-learn` 结项蒸馏，稳定知识回到长期 wiki |
| 配置改坏了回不去 | 所有覆盖先备份到 `~/.ai-workstation/backups/<时间戳>/` |

**适合谁：** 想把 AI 真正用进日常开发的工程师、小团队、要带新人的人。

**不适合谁：** 只想装一个聊天客户端的人。这套东西的重点是「工程化的 AI 工作流」，不是「装个 App」。

---

## 一张图看懂

```mermaid
flowchart TB
  subgraph L1[软件与能力]
    APPS[本机应用<br/>Orca / Magpie / ego lite / Cua Driver]
    CAPS[能力<br/>lark-cli / MCP / 浏览器 / 桌面]
  end

  subgraph L2[控制台]
    TERM[terminal-setup<br/>Zsh + Starship + eza/bat/fzf]
  end

  subgraph L3[Agent 运行时]
    OC[OpenCode V2]
    RULES[AGENTS.md]
    SKILLS[68 Skills]
    AGENTS[18 子代理]
    MCP[6 MCP]
  end

  subgraph L4[工程增强]
    ECC[ECC 精选<br/>12 Skills / 10 Agents / 10 Commands]
    PONY[Ponytail<br/>最小改动 / review / audit]
  end

  subgraph L5[个人配置 · export.sh 备份 / bootstrap.sh 还原]
    MS[mac-setup<br/>Brewfile / 应用 / Node·npm·uv / dotfiles]
    AP[ai-profile<br/>全局规则 / 全部 Skills / 子代理 / 个人设置]
    IDE[ide-config<br/>VSCode / OpenIDEA]
  end

  APPS --> TERM
  TERM --> OC
  OC --> RULES & SKILLS & AGENTS & MCP
  OC --> ECC & PONY
  CAPS --> OC
  OC --> AP
  TERM --> MS
```

**一句话理解分层：**

- **本机软件** 是地基：Orca 给任务开 worktree，Magpie 统一模型入口，ego / Cua 提供浏览器与桌面能力。
- **terminal-setup** 是入口：Shell、提示符、现代 CLI、快捷键。
- **OpenCode V2** 是大脑：读规则、加载 Skills、连模型、调工具。
- **ECC 精选** 是工程体系：计划、TDD、审查、验证、ADR、onboarding、AgentShield。
- **Ponytail** 是编码节制：最小完整改动，能删不写、能复用不新建。
- **Orca + ECC + Ponytail 合起来就是工作流**：worktree 隔离 → 计划 → TDD → 审查 → 验收 → 结项。
- **个人配置** 是你自己的那一份：软件清单、dotfiles、IDE、全局规则和全部 Skills，最后导入，覆盖团队默认版。

---

## 仓库里有什么

| 模块 | 来源 | 负责 | 入口 |
|---|---|---|---|
| 控制台 | [terminal-setup](modules/terminal-setup)（内置） | Zsh / Starship / eza / bat / fd / rg / fzf / zoxide / lazygit / delta | `modules/terminal-setup` |
| Agent 运行时 | [ai-agent-stack](https://github.com/webxiongda/ai-agent-stack) | OpenCode V2 / 规则 / 68 Skills / 18 子代理 / 6 MCP / 跨 Agent 软链 | `modules/ai-agent-stack` |
| 工程增强 | [ECC](https://github.com/affaan-m/ECC) | 精选 12 Skills / 10 Agents / 10 Commands / AgentShield | `modules/ECC` |
| 编码节制 | [Ponytail](https://github.com/DietrichGebert/ponytail) | 最小改动 / review / audit / debt / task-to-PR | `modules/ponytail` |
| 软件 + dotfiles | [mac-setup](modules/mac-setup)（本仓库维护，原 mac-setup） | Brewfile（formula / cask）、应用清单、Node / npm / uv、`.zshrc` / `.gitconfig` / starship / ghostty | `modules/mac-setup/scripts/install.sh` |
| 个人 AI 配置 | [ai-profile](modules/ai-profile)（本仓库维护） | 全局 `AGENTS.md`、全部本地 Skills、子代理、OpenCode 个人设置、`~/.agents` 自测 | `modules/ai-profile/scripts/install.sh` |
| IDE 配置 | [ide-config](modules/ide-config)（本仓库维护，原 mac-ide-config） | VSCode + OpenIDEA 配置 | `modules/ide-config/scripts/install.sh` |

> 前四个是上游 **源码快照**，后三个是本仓库维护的 **个人配置**，由 `./export.sh` 从本机生成。一次 clone 即可完整使用，不需要 submodule / 额外权限。
> `./bootstrap.sh --yes` 会按「控制台 → Agent 运行时 → 个人配置 → 工程增强」的顺序全部装完；只装通用部分加 `--no-personal`。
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

gh repo clone webxiongda/ai-workstation
cd ai-workstation
```

> 本版本不使用 submodule；`modules/` 里已经是完整源码快照。

把旧机器的 `~/.config/ai-workstation/private.tsv`（服务器 IP、飞书 ID 等私有值，不入库）用 AirDrop / 密码管理器复制到新机器同一路径。没有它也能装，规则里会保留 `{{PRIVATE:KEY}}` 占位符，之后补放再跑 `./bootstrap.sh --personal-only --config-only --yes`。

### 3. 先预览，再执行

```bash
./bootstrap.sh --dry-run     # 看会装什么，不改系统
./bootstrap.sh --yes         # 全量：软件 + 终端 + 配置 + ECC + Ponytail + 个人配置
```

只想装其中一层：

```bash
./bootstrap.sh --terminal-only --yes      # 只装终端
./bootstrap.sh --stack-only --yes         # 只装 OpenCode + 规则 + Skills + 工程增强
./bootstrap.sh --integrations-only --yes  # 只装 ECC 精选 + Ponytail
./bootstrap.sh --no-gui --yes             # 不装 Magpie / Orca 等 GUI
./bootstrap.sh --config-only --yes        # 只同步配置
./bootstrap.sh --personal-only --yes      # 只导入个人配置（软件清单 / dotfiles / AI 配置 / IDE）
./bootstrap.sh --yes --no-personal        # 只装通用工作台，不带个人配置
./bootstrap.sh --yes --no-ide             # 不导入 VSCode / OpenIDEA 配置
```

### 以后改了本机配置：一键备份

```bash
./export.sh                  # 软件清单 + dotfiles + IDE + AI 配置 → 仓库（含凭据 / 个人信息检查）
./scripts/selftest.sh
git add modules && git commit -m "chore: 同步本机配置快照" && git push
```

完整换机流程见 [15 · 换机迁移](docs/15-换机迁移.md)。

不想装工程增强：

```bash
./bootstrap.sh --yes --no-ecc --no-ponytail
```

### 4. 验证

```bash
./verify.sh                     # 全量健康检查
./verify.sh --integrations-only # 只查 ECC / Ponytail
./verify.sh --static            # 不依赖已安装 CLI
./verify.sh --personal-only     # 只查个人配置（dotfiles / 规则 / Skills / Brewfile）
./scripts/selftest.sh           # 仓库自测（正例 + 反例）
./scripts/e2e.sh --no-smoke     # 临时 HOME 端到端验收（安装 / 幂等 / 卸载）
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
  A[早上<br/>orca open] --> B[接需求<br/>/ecc-plan]
  B --> C[开 worktree<br/>Orca 隔离]
  C --> D[澄清 + 方案<br/>人确认]
  D --> E[实现<br/>TDD + pre-push]
  E --> F[审查 + 验收<br/>真实证据]
  F --> G[发布 + 结项<br/>/ecc-learn]
  G --> A
```

| 时段 | 动作 | 工具 |
|---|---|---|
| 早上 | 打开工作台，看昨天留下的任务 | `orca open` |
| 接需求 | 把需求、约束、验收标准写成上下文快照 | `/ecc-plan` |
| 开工 | 每个需求一个 worktree，互不踩文件 | Orca |
| 澄清 + 方案 | 产出计划，人确认后再动手 | `/ecc-plan` + Ponytail |
| 实现 | 先写失败测试，再过 lint / test | `/ecc-tdd` + Ponytail |
| 审查 | 代码质量 + 安全检查 + diff review | `/ecc-review` + `/ecc-security` |
| 验收 | 用独立环境的真实证据 | `/ecc-verify` |
| 收尾 | 发布、复盘、沉淀经验 | `/ecc-learn` |

详细闭环见 [09 · 组合拳](docs/09-组合拳.md)。

---

## 目录结构

```text
ai-workstation/
├── README.md                 # 你正在看的这份
├── bootstrap.sh              # 一键导入：统一安装入口（五层编排）
├── export.sh                 # 一键备份：本机个人配置 → 仓库
├── verify.sh                 # 健康检查
├── AGENTS.md                 # 本仓库的 Agent 协作规则
├── PLAN.md                   # 路线图与当前状态
├── CONTRIBUTING.md           # 怎么改、怎么测
├── lib/
│   └── integrations.sh       # ECC + Ponytail 安装编排
├── modules/
│   ├── terminal-setup/       # 上游快照：控制台
│   ├── ai-agent-stack/       # 上游快照：OpenCode V2 / 团队默认规则与 Skills
│   ├── ECC/                  # 上游快照：工程增强
│   ├── ponytail/             # 上游快照：编码节制
│   ├── mac-setup/            # 个人：Brewfile / 应用 / 全局工具 / dotfiles
│   ├── ai-profile/           # 个人：全局规则 / 全部 Skills / 子代理 / 个人设置
│   └── ide-config/           # 个人：VSCode + OpenIDEA
├── payload/
│   └── integrations/ecc/     # ECC 精选清单 / 纪律 / 说明
├── scripts/
│   ├── selftest.sh           # 仓库自测（正例 + 反例）
│   ├── e2e.sh                # 端到端验收（临时 HOME）
│   ├── check-secrets.sh      # 凭据扫描
│   ├── install-integrations.py # OpenCode V2 适配器
│   └── security-scan.sh      # AgentShield 包装
├── docs/                     # 16 章指南（含索引）
└── .github/workflows/ci.yml  # CI：shellcheck + selftest
```

---

## 指南目录

| 章节 | 你会学到 |
|---|---|
| [00 全景](docs/00-全景.md) | 为什么分层，每层边界在哪 |
| [01 快速开始](docs/01-快速开始.md) | 从开箱到第一个需求，30 分钟 |
| [02 控制台](docs/02-控制台.md) | terminal-setup 装什么、快捷键、回滚 |
| [03 Magpie](docs/03-Magpie.md) | 模型网关、端口、provider、成本控制 |
| [04 OpenCode](docs/04-OpenCode.md) | 配置层级、TUI、service、子代理 |
| [05 规则与子代理](docs/05-规则与子代理.md) | `AGENTS.md` 怎么写、18 个代理怎么用 |
| [06 Skills 与 MCP](docs/06-Skills与MCP.md) | 68 + 12 个 Skills、6 个 MCP、安全边界 |
| [07 Orca](docs/07-Orca.md) | worktree、并行 Agent、Automations、手机端 |
| [08 工程闭环](docs/08-工程闭环.md) | 用 ECC + Ponytail 跑完需求 → 方案 → TDD → 验收 → 结项 |
| [09 组合拳](docs/09-组合拳.md) | 一个真实需求从 PRD 到上线的完整闭环 |
| [10 日常维护](docs/10-日常维护.md) | 升级、备份、日志、磁盘、卸载 |
| [11 排错](docs/11-排错.md) | 常见问题的症状 / 原因 / 修法 |
| [12 30 天上手计划](docs/12-30天上手计划.md) | 每周目标、验收标准、复盘节奏 |
| [13 模块索引](docs/13-模块索引.md) | 上游文档、文件地图、命令速查 |
| [14 ECC + Ponytail 最佳方案](docs/14-ECC-Ponytail-最佳方案.md) | 为什么精选而不是全量、12/10/10 选型、与工作流的分工、分阶段路线 |
| [15 换机迁移](docs/15-换机迁移.md) | 旧 Mac 一键备份、新 Mac 一键导入、私有值、手动收尾清单 |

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

./export.sh                       # 一键备份本机配置到仓库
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
结果：PASS 81 / FAIL 0 / SKIP 0（含 mac-setup 44 个、ai-profile 41 个、ide-config 42 个沙箱用例）

自测：./scripts/e2e.sh --no-smoke
结果：PASS 75 / FAIL 0 / SKIP 1

自测：./verify.sh（本机已装 OpenCode / Orca / Magpie / ECC / Ponytail / 个人配置）
结果：PASS 33 / WARN 0 / FAIL 0

覆盖：
  正例：脚本语法、帮助、dry-run 不写入、ECC + Ponytail 安装、个人配置导出 → 临时 HOME 导入往返一致、verify 分层
  反例：空 HOME 的 verify 必须失败、伪造 Token 必须被检出、未登记的公网 IP / 飞书 ID 导出必须失败、
        --personal-only 与 --no-personal 冲突、未导入个人配置时 verify --personal-only 必须失败
  边界：README 文档链接、个人路径 / 凭据扫描、同名 .app 已存在时跳过 cask、幂等重跑、覆盖前备份
未验证：真实 GUI 安装（Magpie / Orca / ego / Cua）与 Magpie 登录，需要桌面环境手动确认
```

> 注：`verify.sh` 的 PASS 数会随本机已安装的可选组件浮动；上面是本机全量安装后的实际结果。

> 本仓库的验收标准：`./scripts/selftest.sh` 退出码 0，且 `./verify.sh` 没有 `FAIL`。

---

## 安全边界

- **仓库公开，个人信息不入库**：服务器 IP、飞书 ID、真名等写在本机 `~/.config/ai-workstation/private.tsv`，导出时换成 `{{PRIVATE:KEY}}`；规则里出现未登记的公网 IP / 飞书 ID 时导出直接失败。
- **零凭据**：没有密码、Token、私钥；`export.sh` 和 `scripts/check-secrets.sh` 都会扫描，命中即中止。
- **先备份再覆盖**：配置写入前备份到 `~/.ai-workstation/backups/<时间戳>/`。
- **个人偏好隔离**：`AGENTS.local.md` 权限 600，不提交；账号 / 服务器只放这里。
- **可回滚**：终端配置有 `*.bak.*`；AI 配置有 `~/.ai-workstation/backups/`；模块是独立快照目录。
- **不碰生产**：只做本机配置，不连接生产库、不部署线上服务。

---

## 想改成私有仓库？

个人配置已经脱敏，公开也安全；如果还是想私有，在 GitHub 仓库设置里改可见性即可，脚本不依赖仓库是否公开（新机器 `gh auth login` 后照常 `gh repo clone`）。

---

## 致谢与许可

- [terminal-setup](modules/terminal-setup)（本仓库内置）· MIT
- [ai-agent-stack](https://github.com/webxiongda/ai-agent-stack) · MIT
- [ECC](https://github.com/affaan-m/ECC) · MIT（精选适配）
- [Ponytail](https://github.com/DietrichGebert/ponytail) · MIT

本仓库代码 MIT。`modules/` 内第三方内容归各自作者所有，许可见 `modules/*/LICENSE` 与 `THIRD_PARTY_NOTICES.md`。
