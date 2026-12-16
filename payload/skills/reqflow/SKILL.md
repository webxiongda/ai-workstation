---
name: reqflow
description: 端到端业务需求 Agent 工作流。用户说“按 reqflow 走 / 端到端做这个需求 / 从 PRD 到上线 / 需求工作流 / 帮我推进这个需求 / 需求闭环”时使用；覆盖上下文、澄清、方案、TDD 实现、CR 协同、验收、发布、结项蒸馏。
---

# reqflow：把需求从进入推进到结项

## 什么时候用

- 一个需求不是「改一行代码」，而是要走「理解 → 方案 → 实现 → 验收 → 发布 → 复盘」；
- 你希望人只在关键门禁点头，其余由 Agent 自主推进；
- 你需要在结项时把稳定知识蒸馏回长期 wiki，而不是让经验留在聊天框。

不适用：单文件小修、纯问答、一次性脚本。

## 四个层，八个阶段

```text
上下文输入层  →  业务专家编排层  →  工具执行层  →  反馈学习层
     ↑                                                    │
     └──────────── 稳定知识蒸馏回长期 wiki ←──────────────┘
```

| # | 阶段 | 产物 | 门禁 |
|---|---|---|---|
| 0 | intake | `context-snapshot.md` | 事实不全就回退补上下文 |
| 1 | clarify | `requirements.md` | G1 需求确认（人工） |
| 2 | plan | `plan.md` | G2 方案确认（人工） |
| 3 | execute | 代码 + 测试 | G3 pre-push 硬门禁 |
| 4 | collaborate | CR / issue 回复 | unresolved 清零 |
| 5 | verify | `verification.md` | 真实环境证据 |
| 6 | release | 发布记录 | 回滚方案就绪 |
| 7 | closeout | `closeout.md` | 人工确认后蒸馏 |

## 先读规范，不靠记忆

```bash
reqflow validate                  # 规范自洽
reqflow list                      # 4 层 / 8 阶段 / 4 门禁
reqflow list --json               # 机器可读，推进前先读
```

**每轮推进前先回答两个问题：当前在哪个阶段？下一个门禁是什么？**
答案来自 `workflow/workflow.json`，不来自对话记忆。

## 初始化一个需求

```bash
reqflow init <requirement-id> --dir ./requirements --hooks
cd ./requirements/<requirement-id>
reqflow status
```

`--hooks` 会在当前 git 仓库安装 pre-push 质量门：变更文件必须有对应测试，lint / test 必须通过。

## 推进与留痕

```bash
reqflow advance clarify --note "已完成第一轮澄清"
reqflow gate requirements-confirmation --approve --by <你> --evidence "CR #12 已确认"
reqflow advance plan
```

每次操作都会写入 `.reqflow.json` 的 `decisions` 和 `decision-log.md`。

## 阶段 Skill 在哪

本机安装后，8 个阶段 Skill 以软链形式放在：

```text
~/.config/opencode/skills/reqflow-intake
~/.config/opencode/skills/reqflow-clarify
~/.config/opencode/skills/reqflow-plan
~/.config/opencode/skills/reqflow-execute
~/.config/opencode/skills/reqflow-collaborate
~/.config/opencode/skills/reqflow-verify
~/.config/opencode/skills/reqflow-release
~/.config/opencode/skills/reqflow-closeout
```

源文件在 `$AI_WORKSTATION_HOME/modules/reqflow/skills/`。
需要某个阶段的详细步骤时，直接读对应的 `SKILL.md`，不要凭记忆编流程。

## 硬规则

1. **不跳门禁**：G1 / G2 必须有人明确确认；没有证据不许进入下一阶段。
2. **不猜事实**：上下文缺失时回退 intake，不要用「假设」补业务规则。
3. **测试先于实现**：execute 阶段先写失败测试，再写实现。
4. **验收要真实证据**：单元测试通过不等于业务正确；用独立环境的可回读证据。
5. **结项才蒸馏**：过程材料先留在项目记忆，稳定知识经人工确认后才进长期 wiki。
6. **不直接改生产**：发布动作必须有人确认；支付 / 储值 / 会员余额类改动先停下来问。

## 和其他层怎么配合

| 层 | 怎么用 |
|---|---|
| Orca | 每个需求一个 worktree，Agent 在隔离目录里推进 |
| OpenCode | 读本 Skill 和阶段 Skill，执行具体命令 |
| Git / GitHub | `reqflow init --hooks` 接 pre-push；CR 评论用 `04-collaborate` |
| 飞书 / Jira / Linear | 工具槽位按你的环境映射，reqflow 本身不绑定平台 |

## 输出要求

汇报时按「阶段 → 产物 → 门禁 → 下一步」四段写，避免大段散文。
每次推进后给出：当前阶段、已过的门禁、未决问题、下一个动作。
