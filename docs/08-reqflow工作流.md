# 08 · reqflow：从 PRD 到上线的闭环

> AI 写代码本身不是瓶颈，**代码之外的串联成本**才是：
> 上下文反复梳理、平台来回切换、反馈留在聊天框、下一次需求又从零开始。
>
> reqflow 把这套串联成本系统化：4 层能力、8 个阶段、4 道门禁、7 份产物、零运行时依赖。

---

## 1. 四层架构

```mermaid
flowchart LR
  subgraph L1[上下文输入层]
    A1[长期业务知识]
    A2[当前需求材料]
    A3[代码事实]
    A4[运行证据]
  end
  subgraph L2[业务专家编排层]
    B1[阶段判断]
    B2[门禁判定]
    B3[回退 / 人工介入]
  end
  subgraph L3[工具执行层]
    C1[需求平台]
    C2[代码 / CR]
    C3[配置平台]
    C4[日志 / 监控]
    C5[文档协作]
  end
  subgraph L4[反馈学习层]
    D1[评论 / issue]
    D2[验收记录]
    D3[结项蒸馏]
    D4[skill 迭代]
  end
  A1 --> B1
  A2 --> B1
  A3 --> B1
  A4 --> B1
  B1 --> B2 --> B3 --> C1
  C1 --> D1
  C2 --> D1
  C4 --> D2
  D1 --> D3
  D2 --> D3
  D3 --> D4
  D4 -->|稳定知识| A1
```

| 层 | 回答的问题 | 关键约束 |
|---|---|---|
| 上下文输入 | Agent 靠什么理解业务 | 按阶段拉取，不是一次性塞 prompt |
| 业务专家编排 | 下一步做什么 | 阶段 / 门禁 / 回退可复现 |
| 工具执行 | 动作怎么落地 | 能力槽位映射到你的平台 |
| 反馈学习 | 下次能不能更好 | 反馈落盘，结项选择性蒸馏 |

---

## 2. 八个阶段

```mermaid
flowchart TD
  S0[0 需求进入<br/>context-snapshot] --> S1[1 需求澄清<br/>requirements]
  S1 -->|G1 人工确认| S2[2 技术方案<br/>plan]
  S2 -->|G2 人工确认| S3[3 实现<br/>TDD]
  S3 -->|G3 hook 硬卡口| S4[4 CR / Issue 协同]
  S4 --> S5[5 验收验证<br/>verification]
  S5 --> S6[6 发布与观察<br/>人工确认]
  S6 --> S7[7 结项沉淀<br/>closeout]
  S7 -.->|下一次需求背景| S0
```

| # | 阶段 | 产物 | 人工介入 |
|---|---|---|---|
| 0 | intake | `context-snapshot.md` | 仅事实源缺失 / 材料冲突 |
| 1 | clarify | `requirements.md` | **G1 确认需求表达** |
| 2 | plan | `plan.md` | **G2 确认方案与验收** |
| 3 | execute | 代码 + 测试 + `progress.md` | G3 由 git hook 自动执行 |
| 4 | collaborate | `decision-log.md` | CR 上评论 |
| 5 | verify | `verification.md` | 真实环境证据 |
| 6 | release | 发布记录 | **人确认发布** |
| 7 | closeout | `closeout.md` | 确认蒸馏候选 |

---

## 3. 四道门禁

| 门禁 | ID | 类型 | 谁执行 | 卡什么 |
|---|---|---|---|---|
| G1 需求澄清 | `requirements-confirmation` | 质量门 | 人 | 目标、边界、验收标准、风险 |
| G2 技术方案 | `plan-confirmation` | 质量门 | 人 | 现状、改动、风险、回滚、验收方式 |
| G3 内部质量 | `internal-quality` | 质量门 | git hook | diff-to-test、lint、test |
| 发布确认 | `release-confirmation` | 审批门 | 人 | 发布动作、观察期 |

**三道质量门 + 一道发布审批门。** G3 不靠提示词自觉，而是 `git pre-push` hook——不做就推不上去。

---

## 4. 七份产物

| 文件 | 阶段 | 作用 |
|---|---|---|
| `context-snapshot.md` | intake | 事实快照，不推理 |
| `requirements.md` | clarify | 需求表达 + 验收标准 |
| `plan.md` | plan | 现状 / 目标 / 不做 / 改动 / 风险 / 回滚 |
| `progress.md` | execute | 实现进度与自测记录 |
| `decision-log.md` | collaborate | 决策与评论留痕 |
| `verification.md` | verify | 真实环境验收证据 |
| `closeout.md` | closeout | 稳定知识 / 流程改进 / 归档 |

---

## 5. 安装

`ai-workstation` 已经接好：

```bash
./bootstrap.sh --workflow-only --yes
```

它做三件事：

1. `~/.local/bin/reqflow` → `modules/reqflow/bin/reqflow.mjs`；
2. `~/.config/opencode/skills/reqflow/SKILL.md` 桥接 Skill；
3. 8 个阶段 Skill 软链到 `~/.config/opencode/skills/reqflow-*`。

验证：

```bash
reqflow validate
reqflow list
```

---

## 6. 初始化一个需求

```bash
cd <你的项目>
reqflow init order-status --dir ./requirements --hooks
cd ./requirements/order-status
reqflow status
```

产物：

```text
requirements/order-status/
├── .reqflow.json          # 状态机 + 决策日志
├── context-snapshot.md
├── requirements.md
├── plan.md
├── progress.md
├── decision-log.md
├── verification.md
└── closeout.md
```

`--hooks` 会在当前 git 仓库安装 `pre-push`：

- 算 `base...HEAD` 的变更文件；
- 源码改动必须有对应测试；
- `lint` / `test` 必须通过；
- 没有 `.reqflow.json` 的仓库直接放行。

---

## 7. 推进与门禁

```bash
# 推进阶段
reqflow advance clarify --note "完成第一轮澄清"

# 记录人工确认
reqflow gate requirements-confirmation --approve \
  --by <你> --evidence "CR #12 已确认"

# 进入下一阶段
reqflow advance plan

# 看当前状态
reqflow status
```

每次操作都会追加到 `.reqflow.json` 的 `decisions`，同时写入 `decision-log.md`。

### 7.1 质量门配置

编辑 `.reqflow.json`：

```json
{
  "quality": {
    "enabled": true,
    "base": "origin/main",
    "sourceGlobs": ["src/**/*.{ts,tsx,java}"],
    "testGlobs": ["**/*.{test,spec}.{ts,tsx}", "src/test/**"],
    "commands": {
      "lint": "npm run lint",
      "test": "npm test"
    }
  }
}
```

| 字段 | 作用 |
|---|---|
| `base` | 算变更的基线，建议 `origin/main` |
| `sourceGlobs` | 哪些算源码 |
| `testGlobs` | 哪些算测试 |
| `commands` | lint / test 命令 |

临时豁免：把 `quality.enabled` 设为 `false`，会明确记录为豁免状态。

---

## 8. 在 OpenCode 里怎么用

桥接 Skill 已经装好。对 Agent 说：

```text
按 reqflow 走 order-status：
先读 reqflow 总入口和 00-intake，产出 context-snapshot，停在 G1 前等我确认。
```

Agent 应该：

1. 读 `~/.config/opencode/skills/reqflow/SKILL.md`；
2. 读对应阶段的 `SKILL.md`；
3. 先回答「当前阶段 / 下一个门禁」；
4. 产出当前阶段文件；
5. 停下等门禁。

**不要让 Agent 跳过 G1 / G2 直接写代码。** 如果它跳了，说明 Skill 没加载或规则没生效。

---

## 9. 在 Orca 里怎么跑

```bash
# 一个需求一个 worktree
orca worktree add feat/order-status

# 在 worktree 里初始化
cd <worktree>
reqflow init order-status --dir ./requirements --hooks

# 启动 OpenCode，按 reqflow 推进
opencode
```

好处：

- 主分支干净；
- 需求产物和代码在同一个 worktree；
- 失败直接丢弃 worktree；
- 多个需求并行互不踩。

---

## 10. 结项蒸馏

```bash
reqflow advance closeout
```

按 `modules/reqflow/templates/closeout.md` 生成三类：

| 类别 | 去哪 |
|---|---|
| 稳定知识 | 长期 wiki（人工确认后） |
| 流程改进 | Skill / prompt 改进候选 |
| 仅归档 | 项目记忆，合并回主干 |

**不直接升级**：过程材料先留在项目记忆，人工确认后才进长期 wiki。

---

## 11. 最小落地顺序

不要一次铺全。按这个顺序，每一步都能独立验证：

1. 只装 `pre-push` hook，先拿到 diff-to-test + lint + test 的硬卡口；
2. 用 `requirements.md` / `plan.md` 模板做 G1 / G2，人只在 CR 上点头；
3. 接验收取证；
4. 最后接结项蒸馏。

---

## 12. 常见问题

| 问题 | 回答 |
|---|---|
| 必须联网吗 | 不需要；CLI 和 hook 只用 Node 内置模块 |
| 必须用 Jira / 飞书吗 | 不；工具槽位是能力名，按你的平台映射 |
| `reqflow` 找不到 | `source ~/.zshrc`；检查 `~/.local/bin` |
| hook 会拦别的仓库吗 | 不会；没有 `.reqflow.json` 直接放行 |
| 能跳过门禁吗 | 能删 hook，但那就退回「靠提示词自觉」 |
| 阶段能回退吗 | 能；`reqflow advance` 到之前的阶段并留痕 |

---

## 13. 深入阅读

- `modules/reqflow/README.md`
- `modules/reqflow/docs/architecture.md`
- `modules/reqflow/docs/lifecycle.md`
- `modules/reqflow/docs/quality-gates.md`
- `modules/reqflow/docs/memory-model.md`
- `modules/reqflow/docs/adoption.md`
- `modules/reqflow/examples/demo-requirement/`
