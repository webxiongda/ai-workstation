# 14 · ECC + Ponytail 最佳集成方案

> **结论：ECC 做「工程体系」，Ponytail 做「编码节制」。**
> 最佳方案不是把 ECC 的 328 个 Skills、72 个 Agents 全量塞进 OpenCode，而是
> **精选 ECC + 常驻 Ponytail + reqflow 门禁 + Orca 隔离**。这样既有体系，又不把上下文和配置撑爆。

---

## 1. 为什么不能全量装 ECC

ECC 很强，但它是「能力超市」，不是「最小可用配置」：

| 全量 ECC | 直接装进 ai-workstation 的后果 |
|---|---|
| 328 Skills / 72 Agents / 99 Commands | 技能目录本身占用大量上下文，Agent 选择困难 |
| 15 个 hooks（格式化、typecheck、通知、自动审批） | 与 OpenCode V2 权限模型、现有插件冲突，噪音大 |
| 独立 memory / instincts / continuous learning | 与 reqflow 的项目记忆、closeout 重复 |
| `install.sh --target opencode` 会按 ECC 形状重写全局配置 | 覆盖现有 68 Skills / 18 Agents / 6 MCP，风险高 |
| 上游每周更新 | 全量跟随会把本项目变成 ECC 镜像，维护成本高 |

Ponytail 的核心原则正好适用于「集成」这件事：**能不加就不加，能复用就复用，只保留任务真正需要的**。

---

## 2. 定位：ECC 与 Ponytail 各管什么

```mermaid
flowchart TB
  subgraph 入口层
    T[terminal-setup]
  end
  subgraph 运行时
    O[OpenCode V2]
    R[AGENTS.md / 68 Skills / 18 Agents / 6 MCP]
  end
  subgraph 工程增强层
    E[ECC 精选<br/>12 Skills / 10 Agents / 10 Commands]
    S[AgentShield<br/>配置 / 密钥 / MCP 安全扫描]
    P[Ponytail<br/>最小改动 / review / audit / debt]
  end
  subgraph 编排层
    A[Orca<br/>worktree / 并行 / Automations]
  end
  subgraph 工作流层
    Q[reqflow<br/>8 阶段 / 4 门禁 / 7 产物]
  end
  T --> O
  O --> R
  O --> E
  O --> S
  O --> P
  A --> O
  Q --> A
  Q --> E
  Q --> P
```

| 层 | 组件 | 负责 | 不负责 |
|---|---|---|---|
| 工程能力 | ECC 精选 | 计划、TDD、审查、验证、ADR、onboarding、影响分析、安全扫描 | 不替代 reqflow 的阶段门禁 |
| 编码节制 | Ponytail | 最小完整改动、复用优先、review / audit / debt | 不砍安全、校验、错误处理、无障碍 |
| 流程 | reqflow | G1 / G2 / G3、产物、结项蒸馏 | 不绑定具体 Agent / 平台 |
| 隔离 | Orca | 一个需求一个 worktree、并行 Agent | 不读规则 / Skills |

**一句话：reqflow 管「什么时候做什么」，ECC 管「怎么做得专业」，Ponytail 管「不要做多」。**

---

## 3. 精选清单（默认安装）

### 3.1 ECC Skills（12）

| Skill | 用途 |
|---|---|
| `coding-standards` | 跨项目编码底线 |
| `backend-patterns` | Node / Express / Next.js 后端模式 |
| `frontend-patterns` | React / Next.js 前端模式与性能 |
| `security-review` | 认证、输入、密钥、API、支付类安全检查 |
| `tdd-workflow` | 红 → 绿 → 重构，80%+ 覆盖 |
| `verification-loop` | build / typecheck / lint / test / security / diff 六步 |
| `api-design` | REST 资源、状态码、分页、错误、版本 |
| `e2e-testing` | Playwright / Page Object / CI / flaky |
| `strategic-compact` | 在阶段边界 compact，不靠自动截断 |
| `architecture-decision-records` | ADR：背景、备选、决定、后果 |
| `codebase-onboarding` | 陌生仓库的架构地图 / 入口 / 数据流 |
| `change-impact` | 改动影响面、调用链、回归范围 |

安装为 `~/.config/opencode/skills/ecc-<id>`，**不覆盖**现有 68 个 Skills。

### 3.2 ECC Agents（10，统一 `ecc-` 前缀）

| Agent | 模式 | 用途 |
|---|---|---|
| `ecc-planner` | 只读 | 需求拆解、实施计划 |
| `ecc-code-reviewer` | 只读 | 正确性、回归、可维护性 |
| `ecc-security-reviewer` | 只读 | OWASP / 密钥 / 权限 / 注入 |
| `ecc-tdd-guide` | 可写 | 先失败测试，再最小实现 |
| `ecc-build-error-resolver` | 可写 | 构建 / 类型错误最小修复 |
| `ecc-refactor-cleaner` | 可写 | 死代码、重复、收敛 |
| `ecc-code-simplifier` | 可写 | 行为不变的前提下简化 |
| `ecc-e2e-runner` | 可写 | E2E 用例、flaky 隔离 |
| `ecc-database-reviewer` | 只读 | SQL / schema / 索引 / 迁移 |
| `ecc-a11y-architect` | 只读 | WCAG 2.2 / 可访问性 |

只读 Agent 在 frontmatter 里 `edit: deny`，避免「审查者顺手改代码」。

### 3.3 ECC Commands（10）

| 命令 | 作用 | 对应 Agent |
|---|---|---|
| `/ecc-plan` | 实施计划 | `ecc-planner` |
| `/ecc-tdd` | TDD 实现 | `ecc-tdd-guide` |
| `/ecc-review` | 代码审查 | `ecc-code-reviewer` |
| `/ecc-security` | 安全审查 | `ecc-security-reviewer` |
| `/ecc-verify` | 六步验证 | 当前 Agent |
| `/ecc-build-fix` | 修构建错误 | `ecc-build-error-resolver` |
| `/ecc-refactor` | 清死代码 | `ecc-refactor-cleaner` |
| `/ecc-e2e` | E2E | `ecc-e2e-runner` |
| `/ecc-learn` | 提取本次经验 | 当前 Agent |
| `/ecc-security-scan` | AgentShield | `ecc-security-reviewer` |

### 3.4 Ponytail

- 常驻插件：`modules/ponytail/.opencode/plugins`（OpenCode V2 本地插件目录）；
- 自动注入 lazy senior dev 规则；
- 命令：`/ponytail`、`/ponytail-review`、`/ponytail-audit`、`/ponytail-debt`、`/ponytail-gain`、`/ponytail-task-to-pr`、`/ponytail-help`；
- 级别：`lite` / `full`（默认）/ `ultra` / `off`。

> Ponytail 是「常驻节流阀」，不是又一套技能目录。它不增加技能数量，只改变写代码的方式。

---

## 4. 默认不装什么

| 不装 | 原因 | 什么时候再考虑 |
|---|---|---|
| ECC 全量 328 Skills | 上下文通胀、选择困难 | 有明确需求且验证过 |
| ECC 全量 72 Agents | 与现有 18 个子代理重叠 | 需要某种语言 / 领域专家时单个加 |
| ECC hooks | 15 个 hook 噪音大，自动审批风险高 | 单独评估、最小 profile |
| ECC memory / instincts | reqflow + closeout 已覆盖主线 | P2 评估 |
| ECC `install.sh --target opencode` | 会重写全局配置 | 永不与本项目叠加 |
| MCP 配置合并 | 现有 6 个 MCP 足够 | 有明确缺口时单独加 |

---

## 5. 与 reqflow 八阶段的映射

| 阶段 | ECC / Ponytail | reqflow 门禁 |
|---|---|---|
| 0 intake | `codebase-onboarding` / `change-impact`；Ponytail「先读再改」 | 事实不全就回退 |
| 1 clarify | `/ecc-plan` + `ecc-planner` 起草需求边界 | **G1 人工确认** |
| 2 plan | `/ecc-plan` + ADR + Ponytail 阶梯 | **G2 人工确认** |
| 3 execute | `/ecc-tdd` + `ecc-tdd-guide`；Ponytail 最小完整改动 | **G3 pre-push hook** |
| 4 collaborate | `/ecc-review` + `ecc-code-reviewer` + `/ponytail-review` | unresolved 清零 |
| 5 verify | `/ecc-verify` + `verification-loop` + `/ponytail-audit` | 真实环境证据 |
| 6 release | `/ecc-security-scan`（AgentShield） | 人确认发布 |
| 7 closeout | `/ecc-learn` + reqflow `closeout` | 人工确认后蒸馏 |

---

## 6. 使用剧本

### 6.1 新功能

```text
/ecc-plan 给订单列表加状态筛选
→ G1 / G2
/ecc-tdd 按 plan 实现
/ecc-review
/ecc-verify
/ponytail-review
→ 合并
```

### 6.2 修 bug

```text
/ecc-build-fix 修复构建错误
/ecc-tdd 补回归测试
/ecc-verify
```

### 6.3 重构 / 清理

```text
/ponytail-audit
/ecc-refactor
/ecc-verify
/ponytail-review
```

### 6.4 安全审查

```text
/ecc-security 检查认证和输入
/ecc-security-scan 扫描 ~/.config/opencode
```

### 6.5 结项

```text
/ecc-learn 提取本次可复用经验
reqflow advance closeout
```

---

## 7. 安装与验证

```bash
# 只装工程增强
./bootstrap.sh --integrations-only --yes

# 或随 Agent 运行时一起装
./bootstrap.sh --stack-only --yes

# 验证
./verify.sh --integrations-only
./scripts/selftest.sh
```

安装后：

```text
~/.config/opencode/skills/ecc-*        # 12 个精选 Skill
~/.config/opencode/agents/ecc-*.md     # 10 个精选子代理
~/.config/opencode/commands/ecc-*.md   # 10 个精选命令
~/.config/opencode/AGENTS.ecc.md       # 精简工程纪律
~/.config/opencode/rules/ecc/          # 按需参考规则
~/.local/bin/ecc-security-scan         # AgentShield 包装脚本
```

可选：

```bash
# 扫描 OpenCode 配置安全面（固定版本 1.6.0）
ecc-security-scan ~/.config/opencode

# 只输出 JSON，便于 CI
ecc-security-scan ~/.config/opencode --format json
```

---

## 8. 验收指标

| 指标 | 目标 |
|---|---|
| `scripts/selftest.sh` | 退出码 0 |
| `verify.sh --integrations-only` | 无 FAIL |
| 技能 / 代理 / 命令数量 | 12 / 10 / 10 |
| 现有能力 | 68 Skills / 18 Agents / 6 MCP 不被覆盖 |
| 命名冲突 | 无（ECC 统一 `ecc-` 前缀） |
| Ponytail 插件 | `opencode.json` 已注册 |
| AgentShield | 包装脚本可执行，固定版本 |
| 上下文 | 不加载 ECC 全量目录 |

---

## 9. 风险与回滚

| 风险 | 缓解 |
|---|---|
| ECC 上游更新导致技能漂移 | 内置快照 + 版本记录，升级前跑 selftest |
| ECC 全量源码拖慢克隆 | 只内置精选的 12/10/10，体积约 0.4MB |
| ECC 技能引用 Claude 专属工具 | 精选技能以 Markdown 指令为主，安装后实测 |
| Ponytail 插件路径随仓库移动失效 | 重新运行 `--integrations-only`；脚本会清理旧路径 |
| AgentShield 需要网络 | 固定版本 + 可先用本机 `agentshield`；CI 可选 |
| 规则冲突 | 全局 `AGENTS.md` 优先；ECC 规则只做参考，不默认注入 |

回滚：

```bash
# 移除 ECC / Ponytail 安装的文件
rm -rf ~/.config/opencode/skills/ecc-*
rm -f  ~/.config/opencode/agents/ecc-*.md
rm -f  ~/.config/opencode/commands/ecc-*.md
rm -f  ~/.config/opencode/AGENTS.ecc.md
rm -f  ~/.config/opencode/commands/ecc-security-scan.md
rm -rf ~/.config/opencode/rules/ecc
# 从 opencode.json 删除 AGENTS.ecc.md / ponytail 插件条目（先备份）
```

> 安装器在覆盖任何文件前都会备份到 `~/.ai-workstation/backups/<时间戳>/`。

---

## 10. 分阶段路线

```mermaid
flowchart LR
  P0[P0 现在<br/>精选 ECC + Ponytail + 文档] --> P1[P1 下一阶段<br/>真实需求验证 + AgentShield CI]
  P1 --> P2[P2 可选<br/>ECC hooks / memory / 更多技能]
```

| 阶段 | 做什么 | 验收 |
|---|---|---|
| P0 | 集成 12/10/10 + Ponytail 插件 + AgentShield | selftest / verify 通过 |
| P1 | 在 2 个真实需求上使用；记录卡点；把 AgentShield 接入 CI | 需求闭环 + 安全扫描 |
| P2 | 按需加 ECC hooks / memory / 单点技能 | 不破坏现有门禁 |

**P2 的准入条件：** 只有在 P1 证明「现有精选不够用」时，才加全量能力；否则保持精简。

---

## 11. 为什么这是最佳方案

1. **ECC 提供体系，Ponytail 提供节制**：一个负责「做得专业」，一个负责「不要做多」；
2. **精选而非全量**：12/10/10 覆盖 80% 日常工程闭环，避免 328 Skills 的上下文通胀；
3. **不覆盖现有能力**：`ecc-` 前缀 + 只增不覆盖 + 备份，现有 68 Skills / 18 Agents / 6 MCP 保持稳定；
4. **和 reqflow 咬合**：每个 ECC / Ponytail 资产都能落到 8 阶段和 4 门禁上，不是孤立工具；
5. **可回滚**：内置快照 + 安装器备份 + 插件路径可重生成；
6. **符合 Ponytail 自身哲学**：连「集成」都只做最小完整版本。

---

## 12. 相关文件

- `payload/integrations/ecc/selection.json`：精选清单
- `payload/integrations/ecc/AGENTS.ecc.md`：精简工程纪律
- `payload/integrations/ecc/README.md`：选型与升级说明
- `scripts/install-integrations.py`：OpenCode V2 适配器
- `scripts/security-scan.sh`：AgentShield 包装
- `modules/ECC` / `modules/ponytail`：内置源码快照
