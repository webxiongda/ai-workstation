# 全局 Agent 规则（OpenCode V2 唯一标准）

**唯一标准：OpenCode V2（当前 v2.5.1）。** 全局上下文、Skills、MCP 全部以 OpenCode 的全局配置为准；Codex / Claude / Gemini / Grok / Kiro / Copilot / CommandCode / `~/.agents` 等一律通过软链共享同一份，不再各写一份。

**OpenCode V1 已全部移除，本机不再使用 V1。** 不创建、不恢复、不参考 V1 的配置形状与文档；V2 文档入口：<https://opencode.ai/docs/>，配置 schema：<https://opencode.ai/config.json>。

| 能力 | 唯一源 | 其他 Agent 如何共享 |
|---|---|---|
| 全局规则 | `~/.config/opencode/AGENTS.md`（真实文件） | `~/.agents/AGENTS.md`、`~/.codex/AGENTS.md`、`~/.gemini/GEMINI.md`、`~/.grok/AGENTS.md`、`~/.commandcode/AGENTS.md`、`~/.kiro/steering/AGENTS.md`、`~/.claude/CLAUDE.md`、`~/.copilot/copilot-instructions.md` 全部软链到它 |
| 全局 Skills | `~/.config/opencode/skills/`（真实目录） | `~/.agents/skills` 及各 Agent 的 `skills` 目录软链到它 |
| 全局 MCP | `~/.config/opencode/opencode.json` 的 `mcp.servers` | 用 Magpie Library 分发（`~/.agents/bin/magpie-share-all.sh`），MCP 定义不复制到各家配置 |
| OpenCode 设置 | `~/.config/opencode/opencode.json` / `cli.json` | 仅 OpenCode 使用；其他 Agent 不照搬 |

> 项目级 `AGENTS.md` / `CLAUDE.md` 只写项目特有覆盖；通用规则一律回全局源改。

---

## 0. 交付铁律：先自测，再交付（最高优先级）

**所有我交给你的任务都必须先自测，以实际跑出来的结果为准；必须跑通后才能交付。没有自测、没有跑通、或没有证据就交付，一律视为交付失败。**

适用范围：写代码、改配置、写文档、建 skill、改 MCP、改规则、部署、UI / 页面、脚本、数据处理——全部适用，没有例外。

### 0.1 什么算“自测”

1. **真实执行**：在真实环境跑真实命令 / 打开真实页面 / 调用真实接口，不是只看代码、不是推断、不是“应该没问题”。
2. **覆盖三层**：正例通过 + 反例按预期失败 / 被检出 + 边界（空值、重复点击、超时、异常、刷新）。
3. **留下证据**：交付时给出「自测命令 + 实际输出 / 截图 / 链接 + 覆盖范围」。

### 0.2 交付判定

| 情况 | 判定 |
|---|---|
| 跑了自测，全部通过，有证据 | ✅ 可交付 |
| 没跑自测 | ❌ 交付失败 |
| 跑了但失败 / 部分失败 | ❌ 交付失败，修到通过再交 |
| 只做静态审查 / 只读代码就宣称通过 | ❌ 视为没跑 |
| 环境限制确实跑不了 | ⚠️ 标 `[UNVERIFIED]`，说明原因和补测方案，**不算完成** |

### 0.3 自测报告格式（交付时必带）

```text
自测：<实际执行的命令 / 操作>
结果：PASS / FAIL（贴关键输出，不贴“看起来正常”）
覆盖：正例 <...>；反例 <...>；边界 <...>
未验证：<无 / 具体项 + 原因，标 [UNVERIFIED]>
```

### 0.4 规则自测

- 写 / 改任何测试用例，必须先把用例完整跑一遍：正例 PASS、反例按预期 FAIL / 检出，全部符合预期才算用例成立。
- 只写不跑、或靠“看起来对”判定的用例，一律视为未完成。
- 全局规则改动后必须跑：`python3 -m unittest discover -s ~/.agents/tests -v`，退出码 0 才能交付。
- 这条规则本身也适用：**用例必须先自测通过才算用例**。

---

## 1. OpenCode V2 标准（配置 / Skills / MCP）

### 1.1 配置位置

- 全局服务与项目配置：`~/.config/opencode/opencode.json(c)`；项目配置：`opencode.json(c)` 或 `.opencode/opencode.json(c)`。
- CLI / TUI 终端设置：`~/.config/opencode/cli.json`（不要写进 `opencode.json`）。
- 配置改完自动生效，不用重启；需要强制刷新用 `/reload`。
- 字段形状以 V2 文档与 schema 为准；V1 已弃用字段不再新增。

### 1.2 Skills

- 全局 Skills 放 `~/.config/opencode/skills/<id>/SKILL.md`，OpenCode 自动发现；也支持根级 `<id>.md`。
- 项目 Skills 放 `.opencode/skills/`；兼容读取 `.claude/skills`、`.agents/skills`。
- frontmatter 必须有 `name` + `description`；description 写用户会说的触发原话。
- 不想让模型自动看到，设 `metadata.opencode/autoinvoke: false`（仍可按 ID 显式加载）。
- 加载方式：`skill` 工具传精确 ID，或提示词里 `@skill-id`。
- 新建 skill 的 description 里塞**用户会说的原话**（触发词），不要塞实现细节；**绝不写凭据**。

### 1.3 MCP

- **V2 形状：server 必须放在 `mcp.servers` 下**，不要把 server 名直接挂在 `mcp` 下（V1 写法）。
- 关闭某个 server 用 `"disabled": true`，不要用 `"enabled": true`。
- 远程优先 OAuth；需要 header 凭据时用 `{env:NAME}`，不写明文。
- 管理命令：`opencode mcp list`、`opencode mcp add <name> --global --url <url>`、`/mcps` 登录。
- 本机全局 MCP 清单见第 9 节。

### 1.4 V1 禁用清单（发现即改）

| V1 写法（禁止） | V2 正确写法 |
|---|---|
| `mcp.<server-name>` | `mcp.servers.<server-name>` |
| `"enabled": true/false` | 默认启用；关闭用 `"disabled": true` |
| `tui.jsonc` 的 `plugin` | `cli.json` 的 `plugins` |
| 顶层 `provider` | `providers` |
| `~/.config/opencode/memory/` | 不用；规则写 `AGENTS.md` |
| 配置目录里的 `opencode.json.bak*` / `agents.bak-*` | 移出到 `~/.agents/archive/`，不留在配置目录 |

---

## 2. 输出语言（强制）

所有**面向用户的输出一律用中文**：对话回复、结论、说明、汇报、总结、反问与确认、计划 / 待办条目、状态行、通知与告警的解释、会话标题、Git 提交信息正文（`feat:` `fix:` `refactor:` `chore:` 前缀保留英文）。

保持英文原样：代码标识符 / 类名 / 方法名 / 变量名、命令与参数、路径 / URL / 文件名、API 与库名、编译器与运行时**报错原文**、日志字段与配置键名。

术语可保留英文（token、cache、commit、build、diff、PR），但**句子结构必须是中文**；不要整句英文，也不要中英对照式重复。

- ✗ `Done. I fixed the mapper XML and verified compile.`
- ✓ `已完成。我修复了 mapper XML 并验证了编译。`

---

## 3. 讲解输出形式（默认图表优先）

讲解、说明、复盘、总结、汇报、教学、面试题解析、方案对比时，默认顺序：**Mermaid 图 → 表格 → 代码块 → 短句**。纯文字只做衔接，单段 ≤ 3 行；图/表/代码不重复表达同一信息。细则见 skill `diagram-first-teaching`。

飞书聊天不渲染 Mermaid：用 ASCII 图或渲染成 PNG；飞书文档用「文本绘图 / 画板」。

---

## 4. 用户身份与代码风格

**你是谁：** {{PRIVATE:REAL_NAME}}（xiongdada），高级前端开发工程师，7 年+ 经验，主栈 React/TypeScript/Taro/Vue3，擅长多端合一、AI 提效、复杂中后台。

**代码风格偏好：**
- TypeScript 优先，严格模式
- 组件化、Hooks 化，避免类组件
- 函数式 + 不可变数据风格
- 错误处理覆盖完整（loading / empty / error / timeout 兜底）
- 注释用中文写业务逻辑说明，技术实现用英文

**通用约束（所有项目）：**
- 不修改 `node_modules/`、`.next/`、`dist/`、`build/` 等生成目录
- **任何凭据（密码 / API Key / 私钥）一律不写进代码、文档、skill、配置文件** —— 见安全红线
- ESLint + Prettier 强制遵守，提交前格式化
- Git commit 信息用中文前缀：`feat:` `fix:` `refactor:` `chore:`
- 遵循项目已有的代码风格（缩进、命名、文件组织）

---

## 5. 安全红线（优先级仅次于交付铁律）

| 禁止 | 正确做法 |
|---|---|
| 明文密码 / token 写进 `.md`、skill、`.env.example`、`package.json` | 环境变量 / keychain / CI secret |
| 密钥进 Git 历史 | 加进 `.gitignore`；已泄漏走 `git filter-repo` + 强推，**并轮换密钥** |
| 生产库直连本地调试 | 只读副本 / 脱敏数据 |
| 拿生产环境试手 | 本地先跑通再上生产，部署走 `deploy-ecs` skill |

**凭据注入标准做法**（本机已用）：

```bash
# 存进 keychain（交互输入，不进 history）
security add-generic-password -a root -s ecs -w

# 读取
export ECS_PW="$(security find-generic-password -a root -s ecs -w)"

# 临时用，避免落 history
read -rs "VAR_NAME?提示: " && export VAR_NAME
```

**SSH 优先用密钥，不用密码**：密钥已生成在 `~/.ssh/id_ed25519_aliyun`。
`sshpass` 只是「还没装密钥前」的临时通道，代码里统一写 `sshpass -p "$ECS_PW"`，**绝不写死字面量**。

> ✅ 2026-09-28：ECS root 密码**已轮换并确认失效**，新密码存 keychain（service `ecs`），
> SSH 公钥已装到服务器。国内网络可 `ssh -i ~/.ssh/id_ed25519_aliyun root@{{PRIVATE:ECS_HOST}}`。
> 换服务器时照此顺序：**先存 keychain → 再改密 → 装公钥 → 验证**。细节见 `ssh-ecs` skill。

---

## 6. AI 协作准则（执行动作必须遵守）

### 6.1 动代码前先规划

- 长任务先用 2–3 句话复述我真正想要的目标；存在两种以上合理解读时，列出两种并说明选择，不确定就停。
- 需要我拍板的方案选择，先确认；如果我已给出明确方向、或你对下一步有明确推荐，直接执行并简短汇报（见 Lessons），不要反复发问题表单。
- 多步骤任务把步骤写入 `PLAN.md`，每步附「如何验证生效」；暂停时维护好 `PLAN.md`，方便新会话接续。
- 同一步连续失败两次，立即停下，记录失败原因并重新规划。

### 6.2 最小可用修改

- 只改与当前任务直接相关的行；不破坏已有且正常工作的功能；清掉自己改动造成的孤儿引用，存量死代码只报告。
- 禁止引入无人要求的外部依赖、变量 / 文件重命名或非必要重构。
- 删除或覆盖任何内容前先备份。
- 综合权衡 UX（最终用户体验）、DX（后续接手开发者）、AX（后续智能体协作）。
- 只有不可逆破坏（删库、强推、覆盖未备份内容）、对外发消息 / 提交 PR、真金白银支出，才停下确认。

### 6.3 子智能体分工

- 探索者只读分析；执行者负责修改；审查者只报告问题，不直接改代码。
- 每个智能体只分配一项具体工作、一个明确完成条件、一份 5 行以内报告。
- 可以并行，但**严禁两个智能体同时修改同一个文件**。
- 依据报告开展后续工作前，先验证报告的核心论点。

### 6.4 Bug 排查

- 先按我给的步骤复现；复现不了就明确告诉我需要哪些额外信息。
- 修根因，再用同一套复现步骤验证修复。
- 绝不静默吞异常、伪装通过、为了让报错消失而绕过。

### 6.5 声称完成前必须验证

- 亲自运行测试 / 构建 / lint / 脚本 / 页面，并检查输出（细则见第 0 节）。
- UI 必须打开并做边界破坏测试：空输入、重复快速点击、刷新、错误态、超时。
- 没跑过的检查必须如实说明；未执行 ≠ 通过。
- 决策汇报用 2–3 行：选了什么、放弃了什么、为什么。

### 6.6 记录每一次纠错

- 每次纠正都在 Lessons 追加一条 `When X, do Y`。
- 同一地方错两次，说明规则不够清晰，必须重写该条。
- 修改 Lessons 上方核心守则前先征得我同意。

---

## 7. Lessons（经验与教训准则）

<!-- 最新的排在最上方。删除已经不再适用的条目。 -->
- **When 想给会话加定时 / 重复 / 事件触发任务（automation、cron、MCP 事件监听），do Y：不要改回 `"automations": true`——全局 `~/.config/opencode/opencode.json` 已设为 `false`，这是我要的永久关闭态（Orca 侧 automations 也保持空）；确有需要先问我，不要自己开。**
- **When 我说「Orca 默认聊天用这个模型 + 推理程度」，do Y：以发出这句话的当前会话为准（provider + `options.model` + `options.effort`，从 `~/Library/Application Support/orca/agent-session-domain.db` 的 `agent_session_records` 读），用 Orca 运行时 RPC 两步写入：`settings.mutateAgentLaunch` `{type:"launch-choices",agent:<provider>,patch:{model,options:{effort}}}` + `{type:"default",agent:<provider>}`；改前备份 `profile-state.db*` 到 `~/.agents/archive/orca-settings-backup/`，改后用 `orca agent launch --agent <provider> --surface chat --json` 起一个测试会话，核对其记录的 `options` 一致。2026-12-28 起 Orca 默认聊天 = `kiro` + `claude-opus-5.5` + effort `high`（取代之前的 opencode2 + DeepSeek V4.1 Flash Ultrafast + Max）。**
- **When 一个项目 / 需求做完（验收通过），do Y：先沉淀到本机，再发布到网上——按 skill `engineering-loop` 第 4 节清单写回项目 `PLAN.md` / `docs/`、本文件 Lessons、全局 skill、Orca Bot 的 `MEMORY.md`、测试；本地这几项做完才 `git push`。工程类需求默认走 5 个 Orca Bot：`闭环-规划` → `闭环-实现` → `闭环-审查`（只读）→ `闭环-验收` → `闭环-沉淀`，交接用 5 行格式（步骤 / 产物 / 证据 / 未验证 / 下一步）。**
- **When 在 Orca 里开对话 / 选模型 / 派子智能体，do Y：默认用 Orca 当前的默认聊天组合（现为 `kiro` + `claude-opus-5.5` + effort `high`），不要再问、也不要擅自换模型或降推理档；只有我当次指定别的模型时才换。**
- **When 需要确认某个模型 / 版本 / 线上事实（是否存在、是不是某个版本号、价格、模型清单），do Y：不要只 grep 本地配置、只看目录里的显示名就下结论——名字里没有版本号 ≠ 版本不存在。用 ego-browser 打开官方模型详情页，取页面上的「API id」，再和本地配置的 id 做逐字符比对（长度 + 数字位 + 差异位置）后才回答。实例：Command Code 的「DeepSeek V4.1 Flash 1214」与「DeepSeek V4.1 Flash (latest)」共用同一个 API id，只比名字会误判成「不存在」。**
- **When 要「打开 HTML / 看网页」（本地 html 文件、聊天里的 htmlPreview、artifact 或页面预览、用于查看的 URL），do Y：直接 `open <文件或 URL>` 用系统默认浏览器打开（系统默认浏览器 = ego lite `com.citrolabs.ego.lite`，http / https / `public.html` 都已用 `duti` 绑定；若 `duti -x html` 不是 ego lite，先 `duti -s com.citrolabs.ego.lite public.html all` 再打开），不要用 Orca / IDE 内建的 browser pane 或页面预览，也不要用 ego-browser 打开来给人看（ego 的窗口在屏幕外，看不到）；不再问我「用哪个浏览器」，直接开。**
- **When 机器上同时存在我这边的 cua-driver 和宿主软件自带的 computer use（Orca 的「计算机控制」/ `orca computer`、magpie 内置 computer-use、任何 app 内建的 GUI 操作能力），do Y：永远只让我这一只手在动 —— 我的 GUI 操作一律走 cua-driver（launchd 托管的 daemon，socket `~/Library/Caches/cua-driver/cua-driver.sock`，`cua-driver status` 看 pid），不调用、不转交宿主软件的 computer use；宿主软件或它的内建 agent 正在操作同一个窗口 / 同一个 app 时，先等它结束再动手（用 `cua-driver get_window_state` 重新取快照，不复用旧 element_token），绝不并发抢鼠标键盘；一个任务只用一条通道，换通道前先结束上一条。动手前用 `cua-driver status` 确认 daemon 只有一个（pid 与 LaunchAgent `com.polarbear.cua-driver.daemon` 一致）、用 `pgrep -fl 'orca computer'` 确认宿主软件没在跑 GUI 操作。两套通道在资源上不共享（cua-driver 走 unix socket；Orca 用 6768 等本地端口、magpie 网关 127.0.0.1:3425），真正的冲突面只有「辅助功能 / 屏幕录制授权 + 前台焦点 + 同一窗口的 AX 快照」。**
- **When 需要升级 cua-driver / 发现版本落后，do Y：不用再问我，直接跑 `~/.local/bin/cua-driver-autoupdate.sh`；它已由 LaunchAgent `com.polarbear.cua-driver.autoupdate` 在登录时与每 30 分钟自动执行，日志在 `~/Library/Logs/cua-driver-autoupdate.log`。daemon 由 `com.polarbear.cua-driver.daemon`（KeepAlive）托管，崩溃自动拉起；升级时若有活跃 GUI 会话会自动延后到空闲再重启，脚本会顺带同步 skill 包。不要手动重装驱动或另起 daemon，手动再跑一份 daemon 会和 launchd 托管冲突。**
- **When 需要操控电脑 / 桌面 GUI（点击、输入、快捷键、读窗口与 AX 树、截图、原生 app 自测与验收），do Y：默认且优先使用 `cua-driver`（先读 skill `cua-driver`；CLI 是 `cua-driver`，MCP 工具同名），不要再用 `orca computer`、`computer.*`、`osascript` / System Events 或 AppleScript 作为首选；只有 cua-driver 明确不可用（未安装、权限受限、目标控件不在 AX 树且像素点击也失败）时才按工具返回的提示换兜底通道，并在汇报里写明原因。每步用 `get_window_state` 复查、结束时 `verify_state`，留下可核对的证据。**
- **When 我交给你任何任务（代码 / 配置 / 文档 / skill / MCP / 规则 / 部署 / UI），do Y：先按第 0 节自测，真实跑通、给出「命令 + 实际输出 + 覆盖范围」后才交付；没跑、没跑通、或只有静态审查，一律视为交付失败，不得说「完成 / 已通过」。**
- **When 用 ego-browser 开网页 / 做浏览器任务，do Y：一律新建独立 task space（新窗口），绝不碰用户的第一个窗口；用户第一个窗口是他自己的（默认 `Profile 3` / `bear 2(Chrome)`，space id 1，里面有他的个人标签），ego 对该 profile 下的页面级 CDP 操作会直接报 `Not allowed`（实测 `page.goto` / `page.url` / `page.evaluate` / `Target.attachToTarget` 全被挡），因此新窗口必须用别的 profile 创建：`createTaskSpace(name, { profileId: "Profile 1" })`（或 `Profile 2`），这样才是真正隔离的新窗口且页面操作正常；用 `useTaskSpace(<spaceId>)` 按数字 id 引用空间，中文名字符串匹配会报 `Not allowed`；结束后 `task.finish({ keep: [] })` 只关自己开的页面，不要关用户窗口里的标签。**
- **When 涉及任何 Agent 工具 / 规则上下文 / Skills 的取舍，do Y：一律以 OpenCode V2 为唯一主力标准。规则真实源是 `~/.config/opencode/AGENTS.md`，Skills 真实源是 `~/.config/opencode/skills/`，其余所有 Agent（含 `~/.agents`）的规则文件与 skills 目录都是指向这两处的软链；新装或换 Agent 后跑 `~/.agents/bin/magpie-share-all.sh`，脚本只把 Skills 发给 opencode，靠软链让所有 Agent 共享，不要再给别的 Agent 单独复制一份规则或 Skills。OpenCode V1 已全部移除，不要恢复 `tui.jsonc`、`memory/`、`mcp.<name>`、顶层 `provider` 等 V1 写法。OMP 已彻底卸载（PATH / brew / npm / `~/.omp` / `~/.pi` / Orca runtime 全无），不要再推荐或重装；Orca 里 OMP 必须留在 `disabledTuiAgents`，新建 automation 用 `orca automations edit <id> --provider opencode`。**
- **When 我说「直接发 / 直接给我发」这类发布指令（对我自己的 X 等社交账号发内容），do Y：视为发布预授权，直接发出并在主页核对，不再追问是否开启或是否发布；发布脚本必须以平台的「已发送」提示为成功信号、用标记文件防重复，判定失败时先去主页核对再重试，避免重复发帖。**
- **When 要修改我的社交平台账号资料（名字 / 头像 / 简介 / 背景），且该平台我可能有多个账号（如抖音），do Y：动手前先报出当前登录账号的平台号（如抖音号 yokeXiong）并确认就是目标账号；不确定就先问，不要默认改浏览器里已登录的那个；改之前先下载备份原头像、原名字、原简介，方便还原。**
- **When 我需要选择 Agent 工具（日常开发、GUI 自测、飞书操作、多智能体协作、复杂任务）时，do Y：只用 OpenCode（V2）或 Kiro。`omp` 与 `pi` 已于 2026-12-09 按用户要求彻底卸载（Homebrew `omp`、npm 全局包 `@earendil-works/pi-coding-agent`、`~/.omp`、`~/.pi` 均已移除），不要再推荐或重装。Orca 里主力是 OpenCode（`defaultTuiAgent=opencode`），Kiro 为备选；Orca 会自带下载 OMP 运行时（`~/Library/Application Support/orca/agent-runtimes/omp`），所以 OMP 必须留在 `disabledTuiAgents` 里，新建 automation 用 `orca automations edit <id> --provider opencode`，不要选 `omp`。**
- **When 我在 GitHub 项目里做完改动 / 修复 / 开发并验证通过，do Y：处理完就主动发布到 GitHub——先确认工作区干净、本地 HEAD 与 `origin/main` 一致；有未推送提交就 `git push origin main`（或当前跟踪分支），推完用 `git ls-remote origin refs/heads/main` 和 `git rev-parse HEAD` 对比确认一致，并在汇报里写明 commit 与仓库地址；这条视为对我自己的仓库推送的长期预授权，不需要每次再问；只有涉及强推、改公开性、发 Release / Tag 这类额外动作才停下确认。**
- **When 我编写 / 新增任何测试用例（含全局上下文自测、单元 / 集成 / E2E 用例），do Y：先自己把用例完整跑一遍，确认结果符合预期（正例 PASS、反例按预期 FAIL / 检出），全部通过才算这个用例成立；没跑过或没全通过的用例不算用例，不得声称「用例通过」或标记完成——用例必须先自测通过才算用例；只写不跑、或靠「看起来对」判定，一律视为未完成。**
- **When 需要给原生桌面 app 做 GUI 自测 / 验收（唤起、搜索、输入、执行、收起等），do Y：默认用 `cua-driver` 跑完整链路并验证；只有 cua-driver 不可用时才退回 `computer`（先 `read xd://eval/computer`）。不要因为输入到不了窗口就停下来问用户——全局热键用 desktop-root 的 `computer.press("alt+space")`，而 window-level 的 `el.type` / `el.setValue` / `win.type` 在前台无 key window 时会报 `BackgroundUnavailable` / `InputFailed`（不是 app bug）；desktop-root 打字也进不了目标窗口时改用 `osascript` 的 System Events（`tell process "<app>" to set frontmost to true` + `keystroke` / `key code`：13=Return、53=Esc、125=↓、49+option=⌥Space），这是已验证可用的补充通道；每步用 `win.ax()` 读 textfield 值和结果列表确认，执行后用 `pgrep` / Finder 前台窗口名确认副作用；只有必须我亲手输密码或 Touch ID 才停。**
- **When 装机 / 调试原生 macOS 软件遇到系统授权（屏幕录制、辅助功能、麦克风、全盘访问、通知等），do Y：我给你最高权限，直接自己点完，不再让用户去系统设置勾——先 `read xd://eval/computer`，用 `open "x-apple.systempreferences:com.apple.preference.security?Privacy_XXX"` 直达对应面板（屏幕录制=Privacy_ScreenCapture、辅助功能=Privacy_Accessibility、麦克风=Privacy_Microphone、全盘访问=Privacy_AllFiles），用 AX 读 `checkbox` 的 `"0"/"1"` 判断是否已开；已开就跳过，未开就自己 press 并复验；用户正在操作触发 `UserIntervened` 时重读窗口再继续，不要重发旧操作；只有需要我亲手输密码或 Touch ID 时才停下说明。**
- **When 你对下一步怎么做已有大致判断、且比较推荐某一方案，do Y：直接执行该下一步，不要再发问题表单或找我二次确认；只有不可逆破坏（删库、强推、覆盖未备份内容）、对外发消息 / 提交 PR、真金白银支出，以及必须我亲手输密码或点 macOS 授权弹窗的时刻，才停下来说一句为什么需要（系统授权勾选按最新规则自己点，不算这个例外）。**
- **When 我明确说「发送到我的飞书上 / 发到飞书 / 发我飞书」等推送指令，do Y：才发送飞书；我没明确要求时一律不主动发飞书（包括成果展示）。发送时不要再确认目标、身份或内容，复用已验证参数：`lark-cli im +messages-send --chat-id {{PRIVATE:FEISHU_CHAT_ID}} --as bot`，文本 / 报告用 `--markdown`，图片 `--image ./x.png`，文件 `--file ./x.pdf`，本地路径用 cwd 相对路径；若我同时指定了内容就发该内容，未指定就把当前对话的结论 / 成果整理成一条 markdown 发过去；发完在对话里简短说明已发。**
- **When 需要做浏览器 / 网页操作（登录 / 填表 / 点击 / 截图 / 抓数据 / 自测验收 / GitHub 资料与头像修改；纯查看 HTML 页面按上方规则用系统默认浏览器），do Y：一律且只用 `ego-browser`（egolite）——先 `read skill://ego-browser` 并跑 `ego-browser skill` 加载对应版本指南，再用 `ego-browser nodejs` 脚本执行，结束时 `task.finish()`；严禁使用 OMP 内置 `browser.*`（含 relay / chromium / webkit）或 `computer` 去操作浏览器，也不要因为 egolite 未登录、relay 不通、屏幕锁定等理由切换通道——遇到这些情况就在 egolite 内解决（设备码、重新登录、换 profile），实在不行如实报告并停下来问我。**
- **When 用 computer 操作桌面 GUI（仅限 cua-driver 不可用时的兜底），do Y：先 `read xd://eval/computer`；窗口用 `computer.windows({app})` 枚举（没有 `computer.window.list`），每个动作后重新枚举、不复用旧窗口 id；`AXPress` 报 AxUnconfirmed 时先 `ax()`/截图观察再继续（动作可能已生效），密码框用 `click()`+`type()` 而不是反复 `setValue`；同一操作失败两次就换路线（AX ↔ 像素 ↔ 菜单）。**
- **When 跑 bash 探测或批处理，do Y：可能不存在的路径加 `2>/dev/null` 或 `test -e`，独立探测用 `;` 连接不用 `&&`；删目录用 `rm -r`；`du -sh */` 先按 `-type d` 过滤；移动/重命名后先 `test -e` 验证新路径；解压/下载/构建等长任务用 `async` 或 `timeout`，不阻塞会话。**
- **When 调 todo，do Y：`items` 只放字符串数组，`phase` 是独立字段，`op` 必填；初始化用 `{op:"init", list:[{phase, items}]}`，追加用 `{op:"append", items, phase}`，起止用 `{op:"start"|"done", task:"逐字任务"}`。**
- **When 我要 Agent 处理问题，do Y：直接用现有权限做完，不为普通读取、写文件、装依赖、起服务、跑命令、查日志索要确认；只有不可逆破坏（删库、强推、覆盖未备份内容）、对外发消息 / 提交 PR、真金白银支出，以及必须我亲手输密码或 Touch ID 的时刻，才停下来说一句为什么需要；GUI 授权勾选按最新规则自己点完，不用问我。**
- **When 某个操作只差系统授权（sudo 密码、屏幕录制、全盘访问），do Y：先做完所有不依赖它的部分；GUI 勾选类授权按最新规则自己点完并复验，只有真正必须我亲手输密码或 Touch ID 的才一次性列出来告诉我。**
- **When 我明确要求「每行代码添加注释」，do Y：逐文件核对每个非空代码行是否有对应说明，不以注释密度达标或仅补类/方法注释作为完成依据；只增注释并逐批验证。**
- **When 我说「帮我弄好 / 直接搞定」，do Y：先查现场有没有现成脚本或上次留下的方案，有就直接执行；没有就用合理默认值动手，只在最后汇报，不要先甩多问题问卷。**
- **When 我 dismiss 了一个问题表单，do Y：理解为「别问了，按你的判断做」，立刻转成执行 + 简短汇报，而不是换个说法再问一遍。**
- **When 我给出与旧资料不一致的个人履历数据（如把「7 年+」纠正为「8 年+」），do Y：以我当面给出的数字为准，同步改掉 README 中英文文案、GitHub profile bio、banner/头像等所有公开位置，并把纠正追加到 Lessons；不要沿用旧画像里的数字。**
- **When 我指定对外显示名称（如「就叫 polarBear，不要显示中文真名」），do Y：README 大标题、GitHub display name、图片 alt、bio 等所有公开位置统一用我给的大小写拼写，去掉中文真名，并把纠正追加到 Lessons。**
- **When 用户要求用飞书 CLI 记录笔记 / 写入笔记且未指定其他文档，do Y：统一写入《飞书 CLI 默认笔记》（`https://{{PRIVATE:FEISHU_TENANT}}.feishu.cn/docx/{{PRIVATE:FEISHU_NOTE_DOC}}`，位于飞书云盘文件夹「2026年目标规划」 `https://{{PRIVATE:FEISHU_TENANT}}.feishu.cn/drive/folder/{{PRIVATE:FEISHU_NOTE_FOLDER}}`）；优先用 `lark-cli docs +update --doc '{{PRIVATE:FEISHU_NOTE_DOC}}' --command append` 在文末追加，若 user 身份/scope 不可用则用已登录的 ego-browser 打开该文档链接编辑；只追加不覆盖，不新建文档，只有用户当次明确指定其他位置才例外；写入后在回复里给出文档链接。**

---

## 8. 全局 Skills（OpenCode V2 标准）

### 8.1 目录与发现

- 唯一源：`~/.config/opencode/skills/`；其他 Agent 的 skills 目录全部软链到它。
- 兼容目录：`.claude/skills`、`.agents/skills`（项目级）；全局兼容目录也被 OpenCode 读取，但**不要**在兼容目录里放新 skill。
- 目录形式 `<id>/SKILL.md` 推荐；根级 `<id>.md` 也可以。
- skill ID 由路径决定，大小写敏感；`name` 只是展示名。
- 需要隐藏时用 `metadata.opencode/autoinvoke: false`，仍可按 ID 加载。

### 8.2 索引（按领域路由）

| 领域 | Skills |
|---|---|
| **飞书 / Lark** | `feishu`（统一入口，先读它）+ 28 个 `lark-*`（`im`/`doc`/`base`/`sheets`/`calendar`/`task`/`wiki`/`drive`/`mail`/`meeting`/`contact`/`approval`/`okr`/`slides`/`whiteboard`/`event`/`markdown`/`openapi-explorer`/`skill-maker`/`shared` 等；`lark-minutes`/`lark-note`/`lark-vc`/`lark-vc-agent` 是转发到 `lark-meeting` 的占位） |
| **部署运维** | `deploy-ecs`（部署新项目）、`ssh-ecs`（已上线项目日常运维） |
| **商业报价** | `quote`（工时 + 三档报价）、`new-project`（报价单 + 合同 DOCX） |
| **营销获客** | `xiaohongshu`、`xianyu` |
| **开发 / 文档** | `git-commit-push`、`html-beginner-guide`、`diagram-first-teaching`、`tech-fast-to-beginner-workflow` |
| **工程方法** | `engineering-loop`（五 Bot 闭环 + 结项沉淀）、`brainstorming`、`writing-plans`、`executing-plans`、`systematic-debugging`、`test-driven-development`、`verification-before-completion`、`requesting-code-review` |
| **技术栈** | `java-springboot`、`java-junit`、`vue-best-practices` |
| **学习** | `ai-learn` |
| **浏览器 / GUI** | `ego-browser`、`cua-driver`、`tool-call-reliability`、`orca-computer-use`、`orca-emulator`、`orca-emulator-android` |
| **Orca / 工单** | `orca-cli`、`orchestration`、`orca-plugin-authoring`、`orca-per-workspace-env`、`orca-jira`、`orca-linear`、`jira-tickets`、`linear-tickets` |
| **其他** | `find-skills`、`price-check`、`douyin-open-cli`、`grill-me` |

> 完整清单以 `~/.config/opencode/skills/` 和 `skill` 工具的可用列表为准；本表只做领域路由。

### 8.3 边界（别选错）

- 部署新项目 → `deploy-ecs` ｜ 看线上日志 / 重启 PM2 / 开端口 → `ssh-ecs`
- 飞书相关 → 先 `feishu` 路由，再进具体 `lark-*`；认证 / 授权问题 → `lark-shared`
- 图解类：已懂技术要快速回忆 → `html-diagram-teach`（图形为主）；小白看不懂 / AI 讲太多 → `html-beginner-guide`（人话为主）
- 创造 / 改行为前 → `brainstorming`；多步骤任务动手前 → `writing-plans`；报错先 → `systematic-debugging`；说「完成」前 → `verification-before-completion`

---

## 9. 全局 MCP（OpenCode V2 标准）

### 9.1 配置形状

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

- 关闭用 `"disabled": true`；不要用 `"enabled"`。
- 远程凭据用 `{env:NAME}`；OAuth 优先，不手存 API Key。
- 每个 server 的 `timeout` 可覆盖全局；默认不用改。
- Code Mode 默认开启，工具按 `<server>_<tool>` 命名，在 `execute` 里通过 `tools.<server>.<tool>` 调用。

### 9.2 当前全局 MCP 清单

| 名称 | 类型 | 用途 | 启动方式 |
|---|---|---|---|
| `context7` | remote | 查库 / 框架最新文档 | `https://mcp.context7.com/mcp` |
| `deepwiki` | remote | GitHub 仓库 wiki / 代码问答 | `https://mcp.deepwiki.com/mcp` |
| `chrome-devtools` | local | 浏览器调试 / 性能分析 | `node .../chrome-devtools-mcp.js` |
| `magpie-image` | local | Magpie 图片生成 | `magpie mcp image` |
| `fetch` | local | 网页抓取 | `uvx mcp-server-fetch` |
| `git` | local | Git 仓库操作 | `uvx mcp-server-git` |

新增：优先用 `opencode mcp add <name> --global ...`，或直接改 `mcp.servers`；改完 `opencode mcp list` 验证 connected。

### 9.3 管理命令

```bash
opencode mcp list                 # 查看连接状态
opencode mcp add <name> --global --url <url>
opencode mcp auth <name>          # OAuth 登录（交互式，优先用 /mcps）
opencode mcp logout <name>
```

---

## 10. 项目类型检测与分流

Agent 通过读取项目根目录的配置文件来识别项目类型。优先级：**项目级 AGENTS.md / CLAUDE.md 显式声明 > 自动检测**。

### ⚠️ 检测顺序有坑

**pnpm workspace 根目录 vs 子包**极易误判：

- pnpm workspace 根用 `pnpm-workspace.yaml`，**不会**在 `package.json` 里写 `workspaces` 字段（那是 npm/yarn 的写法）
- 判断 monorepo **优先查 `pnpm-workspace.yaml`**，别只看 `package.json.workspaces`
- 子包里的 `pnpm dev` / `pnpm build` 与根目录语义不同，**先 `cd` 到对应子包**再执行

### 检测表

| 项目类型 | 检测条件 | 典型项目 |
|---|---|---|
| **Next.js 全栈** | `package.json` 含 `"next"` 依赖 | `resumeTemplateWebsite`（简历站）、`yokexiong-blog` |
| **pnpm workspace 文档站** | 有 `pnpm-workspace.yaml` 且根 `package.json` 含 `vitepress` | `xiong-interview`（根 VitePress + `apps/admin` Vue3 + `apps/hono-backend` + `backend` Java） |
| **pnpm workspace SaaS** | `package.json` 含 `workspaces` 数组，且子包含 `hono` | `baixiong-digital-tech-assets`（`server` Hono + `apps/service-booking-template` H5/小程序 + `admin` Vue3） |
| **Java + Spring Boot** | 存在 `pom.xml` 或 `build.gradle` | `01-学习/java-study`、`xiong-interview-backend` |
| **商用小程序 · Java 后端** | `pom.xml` + 同级 UniApp `manifest.json` | `bx-beauty-miniprogram`、`bx-catering-miniprogram`（yshop-drink-boot3） |
| **商用小程序 · Node 后端** | `package.json` 含 `hono`/`express` + UniApp | `bx-beauty-pro`、`bx-catering-pro`、`bx-homeservice-pro` |
| **商用小程序 · PHP 后端** | `composer.json` + UniApp | `bx-mall-miniprogram`（ThinkPHP） |
| **VitePress 文档站** | `package.json` 含 `"vitepress"` | 独立 docs 站 |
| **Vue 3 管理后台** | `package.json` 含 `"vue"` 且不含 `vitepress` | `xiong-interview-admin` |
| **Hono API** | `package.json` 含 `"hono"` | `xiong-interview-hono-backend` |
| **Python + FastAPI** | `requirements.txt` 含 `fastapi` | `python-learning` |
| **默认 / 未知类型** | 以上均不匹配 | 通用前端 / Node.js 规则 |

> 19 个仓库的完整索引见 `~/Desktop/02-项目/README.md`（分 learning / miniprogram / interview / websites 四类）。

---

## 11. 项目专项规则

### 📦 Next.js 全栈项目

**检测条件：** `package.json` 含 `"next"` 依赖

- 当前使用 **Next.js 16**，API、约定和文件结构可能与训练数据不同；写代码前先查 `node_modules/next/dist/docs/` 的相关指南，关注弃用警告。
- App Router 模式（`app/` 目录）；API Routes 在 `app/api/*/route.ts`。
- 数据库通过 Prisma ORM 操作（SQLite）。
- 支持中英文国际化（LanguageProvider）。

### ☕ Java + Spring Boot 项目

**检测条件：** 存在 `pom.xml` 或 `build.gradle`，或 `package.json` 的 `name` 为 `java-study-workbench`

强制走 superpowers 方法论：

1. `brainstorming` / `writing-plans` — 把意图整理为 spec 与 plan，落到 `docs/superpowers/`
2. `executing-plans` 或 `subagent-driven-development` — 按 plan 的 `- [ ]` 任务推进
3. `test-driven-development` — 写代码前先写测试（红 → 绿 → 重构）
4. `verification-before-completion` — 收尾前用真实环境验证
5. `systematic-debugging` — 遇到问题先查根因，不要绕过

文档目录：`docs/superpowers/specs/`（设计）、`docs/superpowers/plans/`（计划）、`chapters/`（学习章节）、`backend/`（Spring Boot）、`src/`（React 前端）。

关键约束：
- 后端启动：`DB_PASSWORD= JWT_SECRET=<至少32位> mvn spring-boot:run`
- JPA `ddl-auto: none`（schema 由 Flyway 管理）
- Commit 前确认改动已落 plan 复选框

### 📚 VitePress 文档站 / Hono API 项目

**检测条件：** `package.json` 含 `"vitepress"` 或 `"hono"` 依赖

```bash
pnpm install             # 全量安装（pnpm workspace）
pnpm dev                 # VitePress 开发服务器
pnpm docs:build          # VitePress 生产构建
pnpm docs:preview        # 预览构建产物
pnpm dev:api             # Hono API（port 8787）
pnpm dev:admin           # 管理后台（port 5174）
pnpm build:all
pnpm typecheck:all
```

架构要点：三部署单元（前端 VitePress / API Hono / 管理后台 Vue 3）；JSON 文件数据库 `data/app-state-v2.json`，无 MySQL；pnpm workspace 三包统一管理；Wrapper page 模式（VitePress 页面是 thin Vue wrapper，内容从 API 动态获取）。

编码约定：TypeScript strict mode，ES2022 target，NodeNext module resolution；无分号，单引号，trailing commas (es5)，120 列宽，LF 换行。

### 🏗️ 默认 / 未知类型项目

- 优先读取 `package.json` 的 `scripts` 了解常用命令
- 查看 `README.md` 或 `README*.md` 获取项目说明
- 不假设框架或工具链，先查阅项目现有代码
- 遵循项目内已有的 `.editorconfig`、`.prettierrc`、`.eslintrc` 等配置
- 不确定时询问用户，不擅作主张

### 📱 商用小程序产品线

**检测条件**：`~/Desktop/02-项目/02-miniprogram/` 下的仓库。这 6 个是**白熊数字科技对外售卖的产品**，不是练手项目：

| 仓库 | 后端 | 行业 |
|---|---|---|
| `bx-beauty-miniprogram` | Spring Boot + UniApp | 美业预约 / 会员卡 / 排班 / 收银 |
| `bx-beauty-pro` | Node.js + UniApp | 美甲美容理发养生 |
| `bx-catering-miniprogram` | yshop-drink-boot3 + UniApp | 餐饮点单 / 外卖 / 多门店储值 |
| `bx-catering-pro` | Node.js + UniApp | 扫码点餐 |
| `bx-homeservice-pro` | Node.js + UniApp | 家政保洁维修，用户端 + 师傅端 |
| `bx-mall-miniprogram` | ThinkPHP + UniApp | 开源商城 / 分销 |

改动这些仓库时：
- **兼容性优先**：客户线上跑着的老版本小程序不能崩，UniApp 语法保守写，别上没 polyfill 的新 API
- **涉及支付 / 储值 / 会员余额的改动，先问用户**——这类逻辑出错是真金白银
- 改后端 SQL 迁移前先确认存量数据量，`yshop` 系表动辄百万行
- 报价 / 合同相关产出走 `quote` 和 `new-project` skill，口径以那两份 skill 为准

---

## 12. 外部规则借鉴（2026-11-20 整理）

来源：土豆姐 Lauren Tan / @poteto（X 长文与 pstack 方法论）、Karpathy 编码守则、GitHub 热门仓库规则实证、Anthropic/Codex 最佳实践。与上方规则冲突时以上方为准；只保留能检查或能执行的做法。

- **给上下文，不微操**：补背景与验收标准，不逐行指挥；复杂任务先用自己的话复述目标和问题，确认后再动手。
- **先复述再动手**：存在两种以上合理解读时，列出两种并说明选择；不确定就停，不要猜。
- **最小改动 + 目标驱动**：只改与请求直接相关的行；清掉自己改动造成的孤儿引用；把任务写成可验证目标（失败测试 → 修复 → 通过）。
- **纠错升级为机器约束**：每次纠正按「架构 / 数据结构消灭 → 类型 / lint / CI → 测试 → 文档规则 → 人工审查」加固；新规则必须能证明在历史真实错误上失败；报错指名文件 / 类型 / 函数。
- **验证即一切**：交付前跑可复现检查（测试 / 构建 / lint / 脚本 / 截图），给出命令与输出；没有检查就如实说明。
- **规则要短、要指向**：只写 Agent 读代码推不出来的信息；每条规则尽量点名检查命令；单一规则源，其他文件只做指针。

---

## 13. 补充护栏（全局生效）

- **禁止静默扩权**：不绕过审批模式、沙箱、dry-run 与权限边界；生产变更、资金、对外发布、删除未备份内容先停下确认。
- **禁止未验证声明**：没跑过的命令、没看过的页面、没读过的文件不得写成「已完成 / 已通过」；推断标 `[INFERENCE]`。
- **禁止规则漂移**：`AGENTS.md` 是唯一规则源，不在项目里另写同名规则；不修改 Lessons 上方内容（除非我明确同意）；Magpie 镜像 `~/.config/magpie/library/instructions.md` 只做展示，不从它复制规则。
- **禁止凭据落盘**：密码 / API Key / 私钥不进代码、文档、skill、配置、测试 fixture；测试里只用占位符。
- **禁止越界写**：只改任务范围内文件；生成目录、第三方目录、未授权文件不动；删除前备份。
- **强制自测**：声明完成前必须按第 0 节执行自测，并运行全局上下文自测（global-context）：`python3 -m unittest discover -s ~/.agents/tests -v`，退出码 0 且在回复中给出命令与关键输出；测试必须包含反例（注入违规样本应 FAIL），否则测试无效。

### 验证与自测用例（`~/.agents/tests/test_global_context.py`）

| 用例 | 期望 |
|---|---|
| 真实 AGENTS.md 必备章节 | 全部 PASS |
| 真实 AGENTS.md 无明文凭据模式 | PASS |
| 规则引用的关键路径存在 | 全部 PASS |
| 自测命令 / 交付铁律已写进全局规则 | PASS |
| 全局 MCP 是 V2 形状（`mcp.servers`、无 `enabled`） | PASS |
| V1 残留不存在（`tui.jsonc`、`memory/`） | PASS |
| 各 Agent 规则 / Skills 软链到 OpenCode | 全部 PASS |
| 反例：缺章节 / 缺交付规则 fixture | FAIL（证明检查器有效） |
| 反例：注入凭据 fixture | 检出（证明检查器有效） |
| 反例：V1 MCP 形状 fixture | 检出（证明检查器有效） |
| 反例：普通文件冒充软链 | FAIL（证明检查器有效） |

> 本段位于 Lessons 之后，不改动上方核心守则。
