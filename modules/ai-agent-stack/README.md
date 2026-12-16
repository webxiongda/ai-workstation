# AI Agent Stack · 一键复刻 AI 开发机

> 把一台全新的 Mac，从「只有系统」变成和我这台机器一样的 AI 开发机：
> **OpenCode V2 + Orca + Magpie + 终端环境（terminal-setup）+ 68 个 Skills + 18 个子代理 + 6 个 MCP + 一整套全局规则**。
>
> 不是装几个软件，而是把「怎么让 AI 干活」也一起复刻过去：规则、工具、工作流、自测方式、团队协作约定，全部对齐。

---

## 这套东西解决什么问题

| 痛点 | 这套仓库的做法 |
|---|---|
| 新电脑装 AI 工具要折腾一整天 | 一条命令：`./bootstrap.sh --full --with-terminal --yes` |
| 每个人用的 Agent、模型、规则都不一样 | 统一 OpenCode V2 + 统一 `AGENTS.md` + 统一 Skills |
| 装完不会用，不知道怎么让 AI 干活 | 15 章保姆级教程，从终端到多智能体编排 |
| 配置改坏了回不去 | 所有覆盖先备份到 `~/.ai-agent-stack/backups/<时间戳>/` |
| 团队新人上手慢 | 同一套规则、同一套命令、同一套验收标准 |
| 工具越装越多，互相打架 | 明确分层：终端做入口，OpenCode 做运行时，Orca 做编排，Magpie 做模型网关 |

**适合谁：** 需要把 AI 真正用进日常开发的工程师、小团队、以及要带新人的人。

**不适合谁：** 只想装一个聊天客户端的人；这套东西的重点是「工程化的 AI 工作流」，不是「装个 App」。

---

## 30 分钟快速开始

### 0. 前置

- macOS 14+（Apple Silicon 或 Intel 都行；Cua Driver 需要 14+）
- 至少 10GB 可用磁盘（Orca 安装包约 275MB）
- 一个 GitHub 账号（私有仓库需要 `gh auth login`）
- 一个 Magpie 账号（默认模型网关；也可以换成别的 provider）

### 1. 装 Xcode CLT 和 Homebrew

```bash
xcode-select --install
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### 2. 克隆仓库

```bash
# 私有仓库：先登录 GitHub
brew install gh
gh auth login

gh repo clone webxiongda/ai-agent-stack
cd ai-agent-stack
```

> 仓库转为公开后，也可以一行安装：
>
> ```bash
> curl -fsSL https://raw.githubusercontent.com/webxiongda/ai-agent-stack/main/install.sh | bash -s -- --full --yes
> ```

### 3. 先预览，再执行

```bash
./bootstrap.sh --dry-run                    # 看会装什么，不改系统
./bootstrap.sh --full --with-terminal --yes # 全量安装（GUI + 终端环境）
```

如果只想要 AI 配置，不想要终端美化：

```bash
./bootstrap.sh --full --yes
```

终端环境是 `--with-terminal` 显式开启的可选层：它会调用
[terminal-setup](https://github.com/webxiongda/terminal-setup)，部署 Zsh + Starship +
eza/bat/fd/rg + fzf + zoxide + lazygit + delta。所有被覆盖的文件都会先备份。

如果只想同步规则 / Skills / MCP 配置，不装任何软件：

```bash
./bootstrap.sh --config-only --yes
```

### 4. 验证

```bash
./verify.sh --deep
./scripts/selftest.sh
```

看到 `PASS` 且没有 `FAIL` 就说明安装成功。`WARN` 是可选服务没登录（比如飞书、GitHub），不影响 OpenCode 启动。

### 5. 开始用

```bash
source ~/.zshrc
cd <任意项目>
opencode
```

首次进入 OpenCode：

1. 打开 Magpie 并登录，确认本地网关 `127.0.0.1:3425` 正常；
2. 在 OpenCode 里用 `/connect` 选择模型（本仓库默认已配置 `magpie` provider）；
3. 打开 `~/.config/opencode/AGENTS.local.md` 填你的个人信息；
4. 新开一个会话，说一句「读一下 AGENTS.md，然后告诉我你打算怎么协作」。

---

## 全景架构

```mermaid
flowchart TB
  subgraph 硬件层
    MAC[Mac mini / MacBook]
  end

  subgraph 系统层
    MACOS[macOS 14+]
    BREW[Homebrew]
    RUNTIME[Node 24+ / uv / git / gh]
  end

  subgraph 控制台层
    TERM[terminal-setup<br/>Zsh + Starship + eza/bat/fzf]
  end

  subgraph Agent 运行时
    OC[OpenCode V2]
    RULES[AGENTS.md 全局规则]
    SKILLS[68 个 Skills]
    AGENTS[18 个子代理]
    MCP[6 个 MCP]
  end

  subgraph 编排层
    ORCA[Orca ADE]
    WT[Worktree 隔离]
    AUTO[Automations 定时任务]
    MOBILE[手机端 / 远程]
  end

  subgraph 能力层
    MAGPIE[Magpie 模型网关]
    LARK[lark-cli 飞书]
    EGO[ego lite 浏览器]
    CUA[Cua Driver 桌面]
  end

  subgraph 团队对齐
    LOCAL[AGENTS.local.md 个人偏好]
    REPO[本仓库: 规则/Skills/模板]
    SELFTEST[selftest / verify]
  end

  MAC --> MACOS --> BREW --> RUNTIME
  RUNTIME --> TERM
  TERM --> OC
  OC --> RULES & SKILLS & AGENTS & MCP
  OC --> MAGPIE
  ORCA --> OC
  ORCA --> WT & AUTO & MOBILE
  OC --> LARK & EGO & CUA
  RULES --> LOCAL
  REPO --> SELFTEST
  REPO --> RULES
```

**一句话理解分层：**

- **terminal-setup** 是控制台入口：统一的 Shell、提示符、现代 CLI 和快捷键，让后面的命令更顺手。
- **OpenCode V2** 是唯一主力 Agent 运行时：读规则、加载 Skills、连模型、调工具。
- **Orca** 是「多智能体工作台」：给每个任务开 worktree、并行跑多个 Agent、手机上收通知。
- **Magpie** 是模型网关：把不同模型统一成 OpenAI 兼容接口，OpenCode 只连本地 `127.0.0.1:3425`。
- **Skills** 是可复用的工作流；**MCP** 是外部工具接口；**AGENTS.md** 是行为约束。

---

## 一键脚本做了什么

| 步骤 | 内容 | 写入位置 |
|---|---|---|
| 1 | 环境预检：macOS / 架构 / Xcode CLT / 磁盘 / 网络 | 只读 |
| 2 | Homebrew + 基础 CLI：git、gh、jq、rg、fd、fzf、zoxide、eza、bat、starship、uv、node | `/opt/homebrew` |
| 3 | OpenCode V2（官方安装脚本） | `~/.opencode/bin` + `~/.local/bin/opencode` |
| 4 | npm 全局：`@larksuite/cli`、`chrome-devtools-mcp` | Node 全局目录 |
| 5 | uv 工具：`mcp-server-fetch`、`mcp-server-git` | `~/.local/bin` |
| 6 | 可选 GUI：Magpie、Orca、ego lite、Cua Driver | `/Applications` |
| 7 | 可选终端环境：Zsh、Starship、eza、bat、fd、rg、fzf、zoxide、lazygit、delta | `/opt/homebrew` + `~/.zshrc` + `~/.config/starship.toml` |
| 8 | 全局规则、68 个 Skills、18 个子代理、6 个 MCP | `~/.config/opencode` |
| 9 | 跨 Agent 软链：Claude / Codex / Gemini / Grok / CommandCode / Kiro / Copilot | `~/.*` |
| 10 | zsh 集成：PATH、`oc` / `ocr` / `ocm` 别名 | `~/.zshrc` + `~/.config/ai-agent-stack` |
| 11 | 验证 + 备份 | `~/.ai-agent-stack/backups/<时间戳>/` |

**不会做的事：**

- 不会写入任何密码、Token、私钥；
- 不会自动登录你的 GitHub / 飞书 / Magpie；
- 不会改你的浏览器数据、邮件、聊天记录；
- 不会删除 Homebrew 包或 `/Applications` 里的旧应用（重装 GUI 会先移动到 `/Applications/.ai-stack-backup/`）；
- 不会在未加 `--with-terminal` 时改你的 Shell / 提示符 / 终端主题。

---

## 目录结构

```text
ai-agent-stack/
├── README.md                 # 你正在看的这份
├── bootstrap.sh              # 一键安装入口
├── install.sh                # curl 一行安装 / 克隆后转 bootstrap
├── verify.sh                 # 安装后 / 日常健康检查
├── uninstall.sh              # 备份后卸载配置
├── export.sh                 # 从本机刷新 Skills / 子代理 / 模板
├── Brewfile                  # 基础 CLI 清单
├── lib/                      # 安装引擎
│   ├── common.sh             # 日志 / 备份 / 幂等写入
│   ├── preflight.sh          # 环境预检
│   ├── base.sh               # Homebrew / Node / uv
│   ├── tools.sh              # OpenCode / GUI / npm
│   ├── terminal.sh           # 终端环境（terminal-setup）
│   └── config.sh             # 规则 / Skills / 软链 / zsh
├── payload/
│   ├── opencode/
│   │   ├── AGENTS.md         # 团队版全局规则
│   │   ├── AGENTS.local.example.md
│   │   ├── opencode.json.template
│   │   ├── cli.json
│   │   ├── model.default
│   │   ├── agents/           # 18 个子代理
│   │   └── skills/           # 68 个 Skills
│   └── zsh/ai-stack.zsh      # shell 集成
├── scripts/
│   ├── selftest.sh           # 仓库自测（正例 + 反例）
│   └── check-secrets.sh      # 凭据扫描
├── docs/                     # 15 章保姆级教程
└── .github/workflows/ci.yml  # CI：shellcheck + selftest
```

---

## 保姆级教程（按顺序看）

| 章节 | 你会学到 |
|---|---|
| [00 全景](docs/00-全景.md) | 为什么要分层：OpenCode / Orca / Magpie 各自管什么 |
| [01 新机准备](docs/01-新机准备.md) | macOS、Xcode CLT、Homebrew、终端、账号、代理 |
| [02 一键安装](docs/02-一键安装.md) | 每个参数、每一步输出、失败怎么回滚 |
| [03 模型网关](docs/03-模型网关.md) | Magpie 安装 / 登录 / 端口 / 模型切换 / 成本控制 |
| [04 OpenCode V2](docs/04-OpenCode-V2.md) | 配置层级、TUI、service、子代理、常用命令 |
| [05 规则与子代理](docs/05-规则与子代理.md) | `AGENTS.md` 怎么写、个人偏好放哪、18 个子代理怎么用 |
| [06 Skills](docs/06-Skills.md) | Skill 结构、68 个怎么选、怎么加自己的、安全边界 |
| [07 MCP](docs/07-MCP.md) | 6 个 MCP、OAuth、新增、排错 |
| [08 Orca](docs/08-Orca.md) | 安装、worktree、并行 Agent、Automations、手机端 |
| [09 命令行速查](docs/09-命令行速查.md) | 60+ 条常用命令，按工具分组 |
| [10 日常维护](docs/10-日常维护.md) | 更新、备份、日志、磁盘、导出、卸载 |
| [11 排错](docs/11-排错.md) | 20 个常见问题的症状 / 原因 / 修法 |
| [12 团队推广](docs/12-团队推广.md) | 新人 7 天上手计划、对齐指标、PR 约定 |
| [13 演进史](docs/13-演进史.md) | Pi / OMP → Orca → OpenCode V2 的取舍 |
| [14 终端与控制台](docs/14-终端与控制台.md) | terminal-setup：装什么、快捷键、备份、如何跳过 |

---

## 日常最常用的 12 条命令

```bash
opencode                         # 打开 TUI
opencode run "解释这个仓库"        # 一次性执行
opencode models                  # 看模型
opencode mcp list                # 看 MCP 状态
opencode service status          # 看后台服务

orca open                        # 打开 Orca
orca status                      # 看运行时
orca automations list            # 看定时任务

./bootstrap.sh --with-terminal --yes # 只补终端环境
./verify.sh                      # 健康检查
./bootstrap.sh --config-only --yes   # 只同步配置
./scripts/selftest.sh            # 仓库自测
./uninstall.sh --yes             # 卸载（先备份）
```

---

## 桌面上的 Orca 总工作区（推荐）

除了 `ai-agent-stack` 仓库，建议在桌面再建一个 **Orca 文件夹工作区** 作为总入口：

```text
~/Desktop/AI办公环境/
├── README.md / PLAN.md / AGENTS.md
├── 01-环境配置/
├── 02-工作流与模板/
├── 03-团队与培训/
├── 04-素材与截图/
├── 99-归档/
└── projects/              # 后续仓库
```

然后把 `ai-agent-stack` 作为子项目挂进去：

```bash
orca repo add --path "$HOME/Desktop/AI办公环境" --kind folder --json
orca repo add --path "$HOME/Desktop/ai-agent-stack" --json
orca worktree set \
  --worktree "path:$HOME/Desktop/ai-agent-stack" \
  --parent-worktree "path:$HOME/Desktop/AI办公环境" \
  --json
orca worktree ps --json
```

完整说明见 [08 · Orca](docs/08-Orca.md) 第 4 节。这样“文档 / 素材 / 计划”和“安装脚本 / 规则 / Skills”分开，后续加仓库也不会乱。

## 团队对齐机制

这套仓库不是「装完就散」的脚本，它把对齐拆成四层：

| 层 | 文件 | 作用 |
|---|---|---|
| 规则 | `payload/opencode/AGENTS.md` | 所有人遵守同一套交付铁律、安全红线、协作方式 |
| 个人 | `~/.config/opencode/AGENTS.local.md` | 每个人的名字、账号、机器、偏好，不污染团队规则 |
| 能力 | `payload/opencode/skills/` + `agents/` | 同样的 68 个 Skills、18 个子代理 |
| 验收 | `scripts/selftest.sh` + `verify.sh` | 同样的「什么算跑通」标准 |

**推荐做法：**

1. 团队负责人维护本仓库，规则 / Skills 变更走 PR；
2. 新同学 `gh repo clone` + `./bootstrap.sh --full --yes`；
3. 第一周只做三件事：跑通安装、读 `AGENTS.md`、完成一次「计划 → 实现 → 自测 → PR」闭环；
4. 每个人的 `AGENTS.local.md` 不提交，避免把个人账号 / 服务器信息带进团队仓库。

---

## 安全边界

- **仓库默认 private**：包含团队工作流与内部工具说明，不公开。
- **零凭据**：仓库里没有密码、Token、私钥；`scripts/check-secrets.sh` 会在提交前扫描。
- **先备份再覆盖**：所有配置写入前备份到 `~/.ai-agent-stack/backups/<时间戳>/`。
- **个人偏好隔离**：`AGENTS.local.md` 权限 600，不提交；服务器 / chat_id / 账号只放这里。
- **可回滚**：`./uninstall.sh --yes` 把配置移动到备份目录，不直接删除。
- **不碰生产**：仓库只做本机配置，不连接生产库、不部署线上服务。

---

## 常见问题

### Q1：私有仓库怎么一行安装？

```bash
gh auth login
gh repo clone webxiongda/ai-agent-stack
cd ai-agent-stack && ./bootstrap.sh --full --yes
```

`install.sh` 也支持 `curl | bash`，但私有仓库需要提前 `gh auth login` 或恢复 SSH key。

### Q2：没有 Magpie，能用别的模型吗？

可以。两种方式：

1. 在 OpenCode TUI 里 `/connect`，选 Anthropic / OpenAI / DeepSeek / OpenCode Zen 等；
2. 编辑 `~/.config/opencode/opencode.json` 的 `providers` 和 `model`，把 `magpie/...` 换成你的 provider。

详见 [03 模型网关](docs/03-模型网关.md)。

### Q3：会覆盖我已有的配置吗？

会先备份再覆盖。备份在 `~/.ai-agent-stack/backups/<时间戳>/`，路径结构与原文件一致。想恢复时复制回去即可。

### Q4：安装很慢 / 卡住？

- Orca 安装包约 275MB，网络慢时耐心等；
- `brew` 首次安装可能编译，建议先 `brew update`；
- 如果公司代理，先设置 `HTTPS_PROXY` / `ALL_PROXY`，再跑脚本；
- 只想快速体验：`./bootstrap.sh --config-only --yes`，不装 GUI。

### Q5：Apple Silicon / Intel 都支持吗？

支持。脚本用 `uname -m` 自动选 `arm64` / `x64` 的 DMG。Cua Driver 需要 macOS 14+。

### Q6：怎么更新？

```bash
cd ai-agent-stack
git pull
./bootstrap.sh --config-only --yes   # 只更新规则 / Skills / 配置
```

要升级 CLI / GUI：

```bash
./bootstrap.sh --full --yes
```

### Q7：怎么卸载？

```bash
./uninstall.sh --yes          # 配置移到备份目录
./uninstall.sh --yes --purge  # 额外卸载 lark-cli / chrome-devtools-mcp / uv 工具
```

Homebrew 包和 GUI 应用不会自动删除，避免误删你别的项目在用的工具。

### Q8：为什么仓库里没有 `ssh-ecs` / `deploy-ecs` 的真实服务器信息？

这两个 Skill 里与服务器强相关的 IP / 实例 ID 已替换成 `<ECS_HOST>` 等占位符。每个团队按自己的服务器填，不把基础设施信息写进共享仓库。

---

## 版本矩阵（本机实测）

| 组件 | 版本 |
|---|---|
| macOS | 14+（本机 macOS 26） |
| OpenCode | v2.5.1 |
| Orca | 1.4.301 |
| Magpie | 0.1.6350 |
| ego lite | 0.6.5.30 |
| Cua Driver | 0.73.7 |
| terminal-setup | 跟踪 main 最新 |
| lark-cli | 1.0.96 |
| Node | 24+（brew 当前 26.x） |
| uv | 0.13.x |

> 版本会变；安装脚本默认取各工具的最新稳定版。需要固定版本时，在对应命令里加版本号。

---

## 自测报告（本仓库真实跑过）

```text
自测：bash scripts/selftest.sh
结果：PASS 38 / FAIL 0
覆盖：
  正例：脚本语法、JSON 模板、临时 HOME 部署、二次部署幂等、verify --static、帮助命令
  反例：空 HOME 的 verify 必须失败、伪造 GitHub Token 必须被 check-secrets 检出
  边界：dry-run 不写文件、shell 集成块不重复、仓库不含个人路径 / 服务器 IP
未验证：真实 GUI 安装（Orca/ego/Magpie 下载）与 Magpie 登录，需要在本机桌面环境手动确认
```

```text
自测：AI_STACK_TARGET_HOME=/tmp/xxx bash verify.sh --static
结果：PASS
覆盖：AGENTS.md 关键章节、opencode.json 结构、68 Skills、18 子代理、6 MCP、跨 Agent 软链、zsh 集成
```

---

## License

MIT。仓库内的第三方 Skills 归各自作者所有；使用前请确认对应许可证。
