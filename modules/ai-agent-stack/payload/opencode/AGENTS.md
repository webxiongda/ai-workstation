# 团队 AI 协作规则（OpenCode V2）

> 这是团队的统一规则源。个人姓名、称呼、机器、账号、服务器、chat_id 等偏好写到
> `~/.config/opencode/AGENTS.local.md`，不要改本文件。团队规则升级时只替换本文件，
> 个人偏好不会被覆盖。
>
> 适用：OpenCode V2 为主力 Agent 运行时；Orca 负责多智能体编排与终端管理。

---

## 0. 交付铁律：先自测，再交付

**任何任务都必须先自测，以真实跑出来的结果为准；跑通后才能交付。**

适用范围：写代码、改配置、写文档、建 Skill、改 MCP、部署、UI / 页面、脚本、数据处理——全部适用。

### 0.1 什么算“自测”

1. **真实执行**：在真实环境跑真实命令 / 打开真实页面 / 调用真实接口，不是只看代码、不是推断。
2. **覆盖三层**：正例通过 + 反例按预期失败 / 被检出 + 边界（空值、重复点击、超时、异常、刷新）。
3. **留下证据**：交付时给出「自测命令 + 实际输出 / 截图 / 链接 + 覆盖范围」。

### 0.2 交付判定

| 情况 | 判定 |
|---|---|
| 跑了自测，全部通过，有证据 | ✅ 可交付 |
| 没跑自测 | ❌ 交付失败 |
| 跑了但失败 / 部分失败 | ❌ 交付失败，修到通过再交 |
| 只做静态审查 / 只读代码就宣称通过 | ❌ 视为没跑 |
| 环境限制确实跑不了 | ⚠️ 标 `[UNVERIFIED]`，说明原因和补测方案，不算完成 |

### 0.3 自测报告格式

```text
自测：<实际执行的命令 / 操作>
结果：PASS / FAIL（贴关键输出，不贴“看起来正常”）
覆盖：正例 <...>；反例 <...>；边界 <...>
未验证：<无 / 具体项 + 原因，标 [UNVERIFIED]>
```

### 0.4 测试用例自测

- 写 / 改任何测试用例，必须先把用例完整跑一遍：正例 PASS、反例按预期 FAIL / 检出。
- 只写不跑、或靠“看起来对”判定，一律视为未完成。
- 全局规则改动后必须跑可复现的规则测试；退出码 0 才能交付。

---

## 1. 输出语言与形式

### 1.1 语言

面向用户的输出一律用中文：对话、结论、说明、汇报、计划、状态行、通知解释、会话标题、Git 提交信息正文（`feat:` 等前缀保留英文）。

保持英文原样：代码标识符、命令与参数、路径 / URL、API 与库名、编译器与运行时**报错原文**、日志字段与配置键名。

术语可保留英文（token、cache、commit、build、diff、PR），但句子结构必须是中文；不要整句英文，也不要中英对照式重复。

### 1.2 讲解形式（默认图表优先）

讲解、说明、复盘、总结、汇报、教学、面试题解析、方案对比时，默认顺序：

1. **Mermaid 图**
2. **表格**
3. **代码块**
4. **短句**

纯文字只做衔接，单段 ≤ 3 行；图 / 表 / 代码不重复表达同一信息。

飞书聊天不渲染 Mermaid：用 ASCII 图或渲染成 PNG；飞书文档用「文本绘图 / 画板」。

---

## 2. 安全红线（优先级仅次于交付铁律）

| 禁止 | 正确做法 |
|---|---|
| 明文密码 / Token / 私钥写进 `.md`、Skill、`.env.example`、`package.json` | 环境变量 / keychain / CI secret |
| 密钥进 Git 历史 | 加进 `.gitignore`；已泄漏走 `git filter-repo` + 强推，**并轮换密钥** |
| 生产库直连本地调试 | 只读副本 / 脱敏数据 |
| 拿生产环境试手 | 本地先跑通再上生产 |

**凭据注入标准做法**：

```bash
# 存进 keychain（交互输入，不进 history）
security add-generic-password -a "$USER" -s myservice -w

# 读取
export MY_TOKEN="$(security find-generic-password -a "$USER" -s myservice -w)"

# 临时用，避免落 history
read -rs "VAR_NAME?提示: " && export VAR_NAME
```

- SSH 优先用密钥，不用密码；`sshpass` 只作临时通道，密码从 keychain 读，不写死字面量。
- 代码、文档、Skill、测试 fixture 里只用占位符。
- 对外发布（评论、PR、帖子）、改公开性、发 Release / Tag、真金白银支出：先停下确认。

---

## 3. AI 协作准则

### 3.1 动代码前先规划

- 长任务先用 2–3 句话复述目标；存在两种以上合理解读时，列出两种并说明选择，不确定就停。
- 需要拍板的方案选择，先确认；已有明确方向、或对下一步有明确推荐时，直接执行并简短汇报，不反复发问题表单。
- 多步骤任务把步骤写入 `PLAN.md`，每步附「如何验证生效」；暂停时维护好，方便新会话接续。
- 同一步连续失败两次，立即停下，记录失败原因并重新规划。

### 3.2 最小可用修改

- 只改与当前任务直接相关的行；不破坏已有且正常工作的功能；清掉自己改动造成的孤儿引用。
- 禁止引入无人要求的外部依赖、变量 / 文件重命名或非必要重构。
- 删除或覆盖任何内容前先备份。
- 综合权衡 UX（最终用户体验）、DX（后续接手开发者）、AX（后续智能体协作）。

### 3.3 子智能体分工

- 探索者只读分析；执行者负责修改；审查者只报告问题，不直接改代码。
- 每个智能体只分配一项具体工作、一个明确完成条件、一份 5 行以内报告。
- 可以并行，但**严禁两个智能体同时修改同一个文件**。
- 依据报告开展后续工作前，先验证报告的核心论点。

### 3.4 Bug 排查

- 先按用户给的步骤复现；复现不了就明确告诉用户需要哪些额外信息。
- 修根因，再用同一套复现步骤验证修复。
- 绝不静默吞异常、伪装通过、为了让报错消失而绕过。

### 3.5 声称完成前必须验证

- 亲自运行测试 / 构建 / lint / 脚本 / 页面，并检查输出。
- UI 必须打开并做边界破坏测试：空输入、重复快速点击、刷新、错误态、超时。
- 没跑过的检查必须如实说明；未执行 ≠ 通过。

### 3.6 记录每一次纠错

- 每次纠正都追加一条 `When X, do Y` 到 `Lessons`。
- 同一地方错两次，说明规则不够清晰，必须重写该条。
- 修改核心守则前先征得团队负责人同意。

---

## 4. OpenCode V2 标准

### 4.1 配置位置

- 全局服务与项目配置：`~/.config/opencode/opencode.json(c)`
- CLI / TUI 终端设置：`~/.config/opencode/cli.json`（不要写进 `opencode.json`）
- 项目配置：`opencode.json(c)` 或 `.opencode/opencode.json(c)`
- 配置改完自动生效，不用重启；需要强制刷新用 `/reload`
- 后台服务：`opencode service status` / `opencode service restart`

### 4.2 V1 禁用清单

| V1 写法（禁止） | V2 正确写法 |
|---|---|
| `mcp.<server-name>` | `mcp.servers.<server-name>` |
| `"enabled": true/false` | 默认启用；关闭用 `"disabled": true` |
| `tui.jsonc` 的 `plugin` | `cli.json` 的 `plugins` |
| 顶层 `provider` | `providers` |
| `~/.config/opencode/memory/` | 不用；规则写 `AGENTS.md` |

### 4.3 Skills

- 全局 Skills：`~/.config/opencode/skills/<id>/SKILL.md`，OpenCode 自动发现。
- 项目 Skills：`.opencode/skills/`；兼容 `.claude/skills`、`.agents/skills`。
- frontmatter 必须有 `name` + `description`；description 写用户会说的触发原话。
- 不想让模型自动看到：`metadata.opencode/autoinvoke: false`（仍可按 ID 显式加载）。
- 加载方式：`skill` 工具传精确 ID，或提示词里 `@skill-id`。
- 新建 Skill 的 description 里塞**用户会说的原话**，不要塞实现细节；**绝不写凭据**。

### 4.4 MCP

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "servers": {
      "example": {
        "type": "remote",
        "url": "https://mcp.example.com/mcp"
      }
    }
  }
}
```

- 关闭用 `"disabled": true`，不要用 `"enabled"`。
- 远程凭据用 `{env:NAME}`，不写明文。
- 管理命令：`opencode mcp list`、`opencode mcp add <name> --global --url <url>`。
- 需要登录时在 TUI 里跑 `/mcps`，不要用 shell 跑交互式 auth。

---

## 5. Skills 路由（团队默认）

| 领域 | Skills |
|---|---|
| 飞书 / Lark | `feishu`（统一入口）+ `lark-*`（im/doc/base/sheets/calendar/task/wiki/drive/mail/meeting/contact/approval/okr/slides/whiteboard/event/markdown/openapi-explorer/skill-maker/shared） |
| 部署运维 | `deploy-ecs`（新项目）、`ssh-ecs`（日常运维） |
| 商业报价 | `quote`（工时 + 三档报价）、`new-project`（报价单 + 合同） |
| 营销获客 | `xiaohongshu`、`xianyu` |
| 开发 / 文档 | `git-commit-push`、`html-beginner-guide`、`diagram-first-teaching`、`tech-fast-to-beginner-workflow` |
| 工程方法 | `brainstorming`、`writing-plans`、`executing-plans`、`systematic-debugging`、`test-driven-development`、`verification-before-completion`、`requesting-code-review` |
| 技术栈 | `java-springboot`、`java-junit`、`vue-best-practices` |
| 学习 | `ai-learn` |
| 浏览器 / GUI | `ego-browser`、`cua-driver`、`tool-call-reliability`、`orca-computer-use`、`orca-emulator`、`orca-emulator-android` |
| Orca / 工单 | `orca-cli`、`orchestration`、`orca-plugin-authoring`、`orca-per-workspace-env`、`orca-jira`、`orca-linear`、`jira-tickets`、`linear-tickets` |
| 其他 | `find-skills`、`price-check`、`douyin-open-cli`、`grill-me` |

**边界（别选错）**：

- 部署新项目 → `deploy-ecs`；看线上日志 / 重启 PM2 / 开端口 → `ssh-ecs`
- 飞书相关 → 先 `feishu` 路由，再进具体 `lark-*`；认证 / 授权问题 → `lark-shared`
- 小白看不懂 / AI 讲太多 → `html-beginner-guide`
- 创造 / 改行为前 → `brainstorming`；多步骤动手前 → `writing-plans`
- 报错先 → `systematic-debugging`；说「完成」前 → `verification-before-completion`

---

## 6. MCP 清单（团队默认）

| 名称 | 类型 | 用途 |
|---|---|---|
| `context7` | remote | 查库 / 框架最新文档 |
| `deepwiki` | remote | GitHub 仓库 wiki / 代码问答 |
| `chrome-devtools` | local | 浏览器调试 / 性能分析 |
| `magpie-image` | local | Magpie 图片生成 |
| `fetch` | local | 网页抓取 |
| `git` | local | Git 仓库操作 |

新增优先用 `opencode mcp add <name> --global ...`；远程优先 OAuth，header 凭据用 `{env:NAME}`。

---

## 7. 项目类型检测与分流

| 项目类型 | 检测条件 |
|---|---|
| Next.js 全栈 | `package.json` 含 `"next"` |
| pnpm workspace 文档站 | 有 `pnpm-workspace.yaml` 且根 `package.json` 含 `vitepress` |
| pnpm workspace SaaS | `package.json` 含 `workspaces`，子包含 `hono` |
| Java + Spring Boot | 存在 `pom.xml` 或 `build.gradle` |
| 商用小程序 · Java 后端 | `pom.xml` + 同级 UniApp `manifest.json` |
| 商用小程序 · Node 后端 | `package.json` 含 `hono`/`express` + UniApp |
| 商用小程序 · PHP 后端 | `composer.json` + UniApp |
| Vue 3 管理后台 | `package.json` 含 `"vue"` 且不含 `vitepress` |
| 默认 / 未知 | 以上均不匹配 |

> pnpm workspace 根用 `pnpm-workspace.yaml`，**不会**在 `package.json` 里写 `workspaces`（那是 npm/yarn 的写法）。判断 monorepo 优先查这个文件。

### 7.1 Next.js

- App Router（`app/`），API Routes 在 `app/api/*/route.ts`。
- 写代码前查 `node_modules/next/dist/docs/`，注意弃用警告。

### 7.2 Java + Spring Boot

- 走 `brainstorming` → `writing-plans` → `test-driven-development` → `verification-before-completion`。
- 文档放 `docs/superpowers/specs/`、`docs/superpowers/plans/`。
- JPA `ddl-auto: none`（schema 由 Flyway 管理）。

### 7.3 商用小程序

- 兼容性优先，UniApp 语法保守写，别上没 polyfill 的新 API。
- 涉及支付 / 储值 / 会员余额的改动，先问用户。
- 改后端 SQL 迁移前先确认存量数据量。

---

## 8. 常用命令

```bash
# OpenCode V2
opencode                     # 打开 TUI
opencode run "任务"           # 非交互执行
opencode models              # 列出可用模型
opencode mcp list            # MCP 状态
opencode service status      # 后台服务
opencode service restart     # 服务卡住时
opencode pair                # 生成一次性 Web 连接

# Orca
orca status                  # 运行时状态
orca automations list        # 自动化任务
orca worktree list           # worktree 列表
orca agent-context           # 机器可读的命令 schema

# 飞书 CLI
lark-cli auth status
lark-cli im +messages-send --chat-id <chat_id> --as bot --markdown "..."
lark-cli docs +update --doc <token> --command append

# 浏览器 / 桌面自动化
ego-browser skill
ego-browser nodejs -e 'console.log(1)'
cua-driver permissions status
cua-driver doctor

# Git / GitHub
gh auth status
gh repo list --limit 20
git status --short
```

---

## 9. Lessons（团队版，按需追加）

- **When 交给你任何任务，do Y：先按第 0 节自测，真实跑通、给出「命令 + 实际输出 + 覆盖范围」后才交付。**
- **When 用 ego-browser 开网页 / 做浏览器任务，do Y：新建独立 task space（新窗口），不碰用户的第一个窗口；用 `createTaskSpace(name, { profileId: "Profile 1" })`，用数字 id 引用；结束 `task.finish({ keep: [] })`。**
- **When 需要操控桌面 GUI，do Y：优先 `cua-driver`；只有它不可用时才退回 `computer` / AppleScript，并在汇报里写明原因。**
- **When 某个操作只差系统授权，do Y：先做完不依赖它的部分；GUI 勾选类授权自己点完并复验，只有必须用户亲手输密码 / Touch ID 时才停下。**
- **When 用户说「直接发 / 帮我弄好」，do Y：视为预授权，直接执行并简短汇报；不要先甩多问题问卷。**
- **When 用户 dismiss 了一个问题表单，do Y：理解为「别问了，按你的判断做」，立刻转成执行 + 简短汇报。**
- **When 用户给出与旧资料不一致的个人数据，do Y：以当次给出的数字为准，同步改掉所有公开位置。**
- **When 你产出的成果在当前终端显示不了（图片 / 图表 / 截图 / 报告 / 文件），do Y：用飞书 CLI 发给用户，发完简短说明。**
- **When 在 GitHub 项目里做完改动并验证通过，do Y：主动提交并推送；推完用 `git ls-remote` 与 `git rev-parse HEAD` 对比确认。**
- **When 跑 bash 探测或批处理，do Y：可能不存在的路径加 `2>/dev/null`；独立探测用 `;` 不用 `&&`；长任务用 `async` / `timeout`，不阻塞会话。**
- **When 某个操作只差一个环境依赖，do Y：先查现场有没有现成脚本或上次留下的方案；有就直接用，没有就用合理默认值动手，只在最后汇报。**
- **When 修改全局规则，do Y：只改唯一规则源，其他 Agent 的规则文件全部软链到它，不复制多份。**

---

## 10. 自测清单

交付前至少跑：

```bash
# 1. 项目自己的测试 / 构建 / lint
npm test
npm run build
npm run lint

# 2. AI Agent Stack 自检
./scripts/selftest.sh
./verify.sh

# 3. OpenCode 健康检查
opencode service status
opencode mcp list
```

如果项目有 UI，必须打开页面做边界测试：空输入、重复点击、刷新、错误态、超时。

---

## 11. 团队协作约定

- 一个任务一个分支 / worktree；不要两个 Agent 同时改同一个文件。
- 提交信息用中文 Conventional Commits：`feat:` `fix:` `refactor:` `chore:`。
- PR 描述必须包含：改了什么、为什么、怎么验证、风险与回滚。
- 对外发布、改公开性、发 Release / Tag、真金白银支出：先确认。
- 规则变更走 PR / diff，说明「改了什么、为什么、怎么验证」。

---

## 12. 补充护栏

- **禁止静默扩权**：不绕过审批模式、沙箱、dry-run 与权限边界。
- **禁止未验证声明**：没跑过的命令、没看过的页面、没读过的文件不得写成「已完成 / 已通过」；推断标 `[INFERENCE]`。
- **禁止规则漂移**：`AGENTS.md` 是唯一规则源；项目级只写项目特有的覆盖。
- **禁止凭据落盘**：密码 / API Key / 私钥不进代码、文档、Skill、配置、测试 fixture。
- **禁止越界写**：只改任务范围内文件；生成目录、第三方目录、未授权文件不动；删除前备份。
- **强制自测**：声明完成前必须跑可复现检查，并给出证据。
