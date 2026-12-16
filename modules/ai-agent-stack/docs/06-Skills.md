# 06 · Skills：把工作流变成可复用的能力

> Skill 不是插件，也不是提示词。它是一份带 frontmatter 的 Markdown 工作流，Agent 按需加载。

---

## 1. Skill 是什么

```mermaid
flowchart LR
  A[用户请求] --> B[Agent 匹配 description]
  B -->|命中| C[加载 SKILL.md]
  C --> D[按步骤执行 / 调用脚本]
  D --> E[产出 + 验证]
  B -->|未命中| F[直接回答]
```

一个 Skill 目录：

```text
~/.config/opencode/skills/<id>/
├── SKILL.md          # 必需
├── references/       # 可选：详细文档
├── scripts/          # 可选：脚本
└── assets/           # 可选：模板 / 图片
```

`SKILL.md` 的 frontmatter：

```markdown
---
name: my-skill
description: 一句话说明什么时候用。写用户会说的原话，不要写实现细节。
---

# My Skill

## 适用场景
...

## 步骤
1. ...
2. ...

## 验收
...
```

**关键：** `description` 是 Agent 选不选这个 Skill 的主要依据。写“用户会说什么”，不要写“内部怎么实现”。

---

## 2. 发现与加载

| 位置 | 作用 |
|---|---|
| `~/.config/opencode/skills/<id>/SKILL.md` | 全局 Skills |
| `.opencode/skills/` | 项目 Skills |
| `.claude/skills`、`.agents/skills` | 兼容目录 |

加载方式：

- 模型根据 `description` 自动选择；
- 显式：`skill` 工具传精确 ID，或提示词里 `@skill-id`；
- 不想被自动看到：`metadata.opencode/autoinvoke: false`（仍可显式加载）。

> 本仓库把 `~/.claude/skills`、`~/.codex/skills` 等全部软链到 `~/.config/opencode/skills`，所以一份 Skill 所有 Agent 共享。

---

## 3. 68 个 Skills 地图

按领域分（完整列表以 `~/.config/opencode/skills/` 为准）：

| 领域 | 代表 Skills | 什么时候用 |
|---|---|---|
| 飞书 / Lark（28） | `feishu`、`lark-im`、`lark-doc`、`lark-base`、`lark-sheets`、`lark-calendar`、`lark-task`、`lark-wiki`、`lark-drive`、`lark-mail`、`lark-meeting`、`lark-approval`、`lark-okr`、`lark-slides`、`lark-whiteboard`、`lark-event`、`lark-markdown`、`lark-openapi-explorer`、`lark-skill-maker`、`lark-shared` | 飞书任何操作，先走 `feishu` 路由 |
| 部署运维 | `deploy-ecs`、`ssh-ecs` | 部署新项目 / 看线上日志 / 重启服务 |
| 商业报价 | `quote`、`new-project` | 报价、合同、DOCX |
| 营销获客 | `xiaohongshu`、`xianyu` | 小红书、闲鱼文案 |
| 开发 / 文档 | `git-commit-push`、`html-beginner-guide`、`diagram-first-teaching`、`tech-fast-to-beginner-workflow` | 提交、图解、小白教程 |
| 工程方法 | `brainstorming`、`writing-plans`、`executing-plans`、`systematic-debugging`、`test-driven-development`、`verification-before-completion`、`requesting-code-review` | 需求澄清、计划、调试、TDD、验收、审查 |
| 技术栈 | `java-springboot`、`java-junit`、`vue-best-practices` | Java / Vue 项目 |
| 学习 | `ai-learn` | 系统学习 + 间隔复习 |
| 浏览器 / GUI | `ego-browser`、`cua-driver`、`tool-call-reliability`、`orca-computer-use`、`orca-emulator`、`orca-emulator-android` | 网页自动化、桌面自动化、模拟器 |
| Orca / 工单 | `orca-cli`、`orchestration`、`orca-plugin-authoring`、`orca-per-workspace-env`、`orca-jira`、`orca-linear`、`jira-tickets`、`linear-tickets` | 多智能体、Jira / Linear |
| 其他 | `find-skills`、`price-check`、`douyin-open-cli`、`grill-me` | 找技能、查价、抖音 CLI |

> 本机有两个 Skill 是指向已不存在目录的断链（`html-diagram-teach`、`herdr`），
> 已从模板排除，避免新机装出坏链接；需要时先安装对应上游 Skill。

### 怎么选

1. 先看任务属于哪个领域；
2. 飞书先 `feishu`，再进具体 `lark-*`；
3. 工程任务按顺序：`brainstorming` → `writing-plans` → `test-driven-development` → `verification-before-completion`；
4. 不确定时让 Agent 自己用 `find-skills` 找，但不要让它一次加载太多。

---

## 4. 创建一个 Skill

### 4.1 目录

```bash
mkdir -p ~/.config/opencode/skills/my-workflow
```

### 4.2 `SKILL.md`

```markdown
---
name: my-workflow
description: 当用户说「用我的发布流程」时使用，按固定步骤检查并发布前端项目。
---

# 我的发布流程

## 前置检查
- 当前目录有 `package.json`
- `git status` 干净
- 已登录部署平台

## 步骤
1. `pnpm install`
2. `pnpm typecheck && pnpm test && pnpm build`
3. 检查 `dist/` 产物
4. 部署到测试环境
5. 冒烟测试：打开首页、登录页、核心接口

## 验收
- 构建退出码 0
- 测试全部通过
- 测试环境可访问
- 失败时回滚到上一个版本

## 安全
- 不把 token 写进命令
- 部署前确认目标环境
```

### 4.3 加脚本（可选）

```text
scripts/deploy.sh
```

在 `SKILL.md` 里写清楚调用方式、参数、依赖。

### 4.4 触发方式

- 自动：`description` 命中用户原话；
- 显式：`@my-workflow` 或 `skill` 工具传 `my-workflow`。

---

## 5. 组织建议

| 做法 | 好处 |
|---|---|
| 一个 Skill 只做一件事 | 容易被选中，容易维护 |
| `description` 写用户原话 | 提高命中率 |
| 把长文档放 `references/` | 主文件短，加载快 |
| 脚本放 `scripts/`，用相对路径 | 可移植 |
| 在 `SKILL.md` 写“验收” | Agent 知道什么时候算完成 |

---

## 6. 安全边界

- **绝不写凭据**：密码、Token、私钥只从环境变量 / keychain 读。
- **不写客户数据**：示例用假数据。
- **脚本要可审计**：不要 `curl | bash` 来源不明的脚本。
- **权限最小化**：只读就只读，不要默认 `rm -rf`。
- **第三方 Skill**：引入前读一遍脚本；不确定就不装。

`check-secrets.sh` 会扫描仓库里的 Skill，发现常见 token 会直接失败。

---

## 7. 排错

| 现象 | 原因 | 修复 |
|---|---|---|
| Skill 不被选中 | `description` 太抽象 | 改成用户会说的原话 |
| 显式加载失败 | ID / 目录名不一致 | 目录名 = `name`，重启 / `/reload` |
| 脚本找不到 | 用了绝对路径 / 没执行权限 | 改相对路径，`chmod +x` |
| 加载了旧内容 | 缓存 | `/reload` 或重启 OpenCode |
| 中文乱码 | 文件编码 | 统一 UTF-8 |

---

## 8. 更新与贡献

```bash
# 从本机导出到仓库
./export.sh

# 自测
./scripts/selftest.sh

# 提交
git add payload/opencode/skills
git commit -m "feat: 新增 xxx skill"
```

团队贡献 Skill 时：

1. 放 `payload/opencode/skills/<id>/`；
2. 写清 `description`、步骤、验收、安全边界；
3. 跑 `selftest`；
4. PR 说明使用场景和验证方式。

下一篇：[07 · MCP](07-MCP.md)
