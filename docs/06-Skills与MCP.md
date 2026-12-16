# 06 · Skills 与 MCP：能力从哪来

> Skill 是可复用的工作流，MCP 是外部工具接口。
> 两者都不是越多越好：Skill 决定「怎么做」，MCP 决定「能碰到什么」。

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

```text
~/.config/opencode/skills/<id>/
├── SKILL.md          # 必需
├── references/       # 可选：详细文档
├── scripts/          # 可选：脚本
└── assets/           # 可选：模板 / 图片
```

```markdown
---
name: my-skill
description: 一句话说明什么时候用。写用户会说的原话，不要写实现细节。
---

# My Skill

## 适用场景
## 步骤
## 验收
```

**关键：** `description` 是 Agent 选不选这个 Skill 的主要依据。写「用户会说什么」，不要写「内部怎么实现」。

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

> 所有 Agent 的 skills 目录都软链到 `~/.config/opencode/skills`，一份 Skill 全部共享。

---

## 3. 68 个 Skills 地图

| 领域 | 代表 Skills | 什么时候用 |
|---|---|---|
| 飞书 / Lark（28） | `feishu`、`lark-im`、`lark-doc`、`lark-base`、`lark-sheets`、`lark-calendar`、`lark-task`、`lark-wiki`、`lark-drive`、`lark-mail`、`lark-meeting`、`lark-approval`、`lark-okr`、`lark-slides`、`lark-whiteboard`、`lark-event`、`lark-markdown`、`lark-openapi-explorer`、`lark-skill-maker`、`lark-shared` | 飞书操作，先走 `feishu` 路由 |
| 部署运维 | `deploy-ecs`、`ssh-ecs` | 部署新项目 / 看日志 / 重启服务 |
| 商业报价 | `quote`、`new-project` | 报价、合同、DOCX |
| 营销获客 | `xiaohongshu`、`xianyu` | 小红书、闲鱼文案 |
| 开发 / 文档 | `git-commit-push`、`html-beginner-guide`、`diagram-first-teaching`、`tech-fast-to-beginner-workflow` | 提交、图解、小白教程 |
| 工程方法 | `brainstorming`、`writing-plans`、`executing-plans`、`systematic-debugging`、`test-driven-development`、`verification-before-completion`、`requesting-code-review` | 澄清、计划、调试、TDD、验收、审查 |
| 技术栈 | `java-springboot`、`java-junit`、`vue-best-practices` | Java / Vue 项目 |
| 学习 | `ai-learn` | 系统学习 + 间隔复习 |
| 浏览器 / GUI | `ego-browser`、`cua-driver`、`tool-call-reliability`、`orca-computer-use`、`orca-emulator`、`orca-emulator-android` | 网页 / 桌面 / 模拟器自动化 |
| Orca / 工单 | `orca-cli`、`orchestration`、`orca-plugin-authoring`、`orca-per-workspace-env`、`orca-jira`、`orca-linear`、`jira-tickets`、`linear-tickets` | 多智能体、Jira / Linear |
| 其他 | `find-skills`、`price-check`、`douyin-open-cli`、`grill-me` | 找技能、查价、抖音 CLI |

安装 reqflow 后额外多 9 个：

```text
reqflow           # 总入口
reqflow-intake    # 上下文
reqflow-clarify   # G1
reqflow-plan      # G2
reqflow-execute   # TDD
reqflow-collaborate
reqflow-verify
reqflow-release
reqflow-closeout
```

安装 ECC 精选后额外多 12 个 `ecc-*` Skills：

| Skill | 用途 |
|---|---|
| `ecc-coding-standards` | 跨项目编码底线 |
| `ecc-backend-patterns` | Node / Express / Next.js 后端 |
| `ecc-frontend-patterns` | React / Next.js 前端 |
| `ecc-security-review` | 认证 / 输入 / 密钥 / API |
| `ecc-tdd-workflow` | 红 → 绿 → 重构 |
| `ecc-verification-loop` | build / typecheck / lint / test / security / diff |
| `ecc-api-design` | REST 设计 |
| `ecc-e2e-testing` | Playwright / CI / flaky |
| `ecc-strategic-compact` | 阶段边界 compact |
| `ecc-architecture-decision-records` | ADR |
| `ecc-codebase-onboarding` | 陌生仓库 onboarding |
| `ecc-change-impact` | 改动影响分析 |

Ponytail 不增加技能目录：它通过插件注入常驻规则，并注册
`/ponytail`、`/ponytail-review`、`/ponytail-audit` 等命令。

### 怎么选

1. 先看任务属于哪个领域；
2. 飞书先 `feishu`，再进具体 `lark-*`；
3. 工程任务按顺序：`brainstorming` → `writing-plans` → `ecc-plan` → `ecc-tdd` → `ecc-review` → `ecc-verify`；
4. 不确定时让 Agent 用 `find-skills`，但不要一次加载太多；
5. 编码默认走 Ponytail：能复用不新建，能删不写，不砍安全 / 校验 / 错误处理。

---

## 4. 创建一个 Skill

```bash
mkdir -p ~/.config/opencode/skills/my-workflow
```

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
5. 冒烟测试：首页、登录页、核心接口

## 验收
- 构建退出码 0
- 测试全部通过
- 测试环境可访问
- 失败时回滚到上一个版本

## 安全
- 不把 token 写进命令
- 部署前确认目标环境
```

---

## 5. MCP：两种类型

```mermaid
flowchart LR
  OC[OpenCode] --> L[local MCP<br/>本机进程]
  OC --> R[remote MCP<br/>HTTP / OAuth]
  L --> F[fetch / git / chrome / magpie-image]
  R --> C[context7 / deepwiki]
```

| 类型 | 配置 | 适合 |
|---|---|---|
| `local` | `command` + `environment` | 本机工具、文件 / 浏览器权限 |
| `remote` | `url` | SaaS、文档、远程 API |

---

## 6. 默认的 6 个 MCP

| 名称 | 类型 | 作用 | 依赖 |
|---|---|---|---|
| `context7` | remote | 查库 / 框架最新文档 | 网络 |
| `deepwiki` | remote | GitHub 仓库 wiki / 代码问答 | 网络 |
| `chrome-devtools` | local | 浏览器调试 / 性能分析 | Node / npx |
| `fetch` | local | 网页抓取 | uv / uvx |
| `git` | local | Git 仓库操作 | uv / uvx |
| `magpie-image` | local | Magpie 图片生成 | Magpie.app |

V2 形状：

```jsonc
{
  "mcp": {
    "servers": {
      "context7": {
        "type": "remote",
        "url": "https://mcp.context7.com/mcp"
      },
      "fetch": {
        "type": "local",
        "command": ["uvx", "mcp-server-fetch"],
        "environment": { "DO_NOT_TRACK": "1" }
      }
    }
  }
}
```

**禁止 V1 写法：**

```jsonc
{
  "mcp": {
    "context7": { "type": "remote" }   // 错：V2 不认
  }
}
```

关闭某个 server 用 `"disabled": true`，不要用 `"enabled": true`。

---

## 7. 新增一个 MCP

```jsonc
{
  "mcp": {
    "servers": {
      "my-server": {
        "type": "local",
        "command": ["/absolute/path/to/bin", "--flag"],
        "environment": {
          "API_KEY": "{env:MY_API_KEY}"
        }
      }
    }
  }
}
```

步骤：

1. 编辑 `~/.config/opencode/opencode.json`；
2. `python3 -m json.tool` 验证 JSON；
3. `opencode mcp list`；
4. 在 TUI 里 `/mcps` 登录（远程 OAuth）；
5. 看日志 `~/.local/share/opencode/log/opencode.log`。

**凭据只走 `{env:NAME}` 或 OAuth，不写明文。**

---

## 8. 排错

| 现象 | 原因 | 修复 |
|---|---|---|
| `opencode mcp list` 报错 | JSON 语法 / V1 形状 | 检查 `mcp.servers` |
| MCP 启动失败 | 命令路径 / 依赖缺失 | 手动跑 `command` 看报错 |
| 远程 MCP 401 | OAuth 未登录 | `/mcps` 登录 |
| `magpie-image` 失败 | Magpie 未装 / 未登录 | 打开 Magpie；或 `"disabled": true` |
| 工具列表为空 | 配置没加载 | `/reload`；看启动日志 |

---

## 9. 安全边界

- Skill 里不写密码、Token、私钥；
- Skill 不直接连生产库；需要时走只读副本 / 脱敏数据；
- 外部 MCP 只给必要权限；
- 第三方 Skill 使用前看许可证和脚本内容；
- 不把 `~/.config/magpie/`、`.env`、keychain 内容提交到仓库。

---

## 10. 深入阅读

- `modules/ai-agent-stack/docs/06-Skills.md`
- `modules/ai-agent-stack/docs/07-MCP.md`
- `modules/reqflow/skills/README.md`
- `payload/integrations/ecc/README.md`
- [14 · ECC + Ponytail 最佳方案](14-ECC-Ponytail-最佳方案.md)
