---
name: engineering-loop
description: 工程闭环 · 五个 Orca Bot 的本地工作流。当用户说「按工程闭环做」「走五步闭环」「开个需求」「交给五个 Bot」「派给规划 / 实现 / 审查 / 验收 / 沉淀 Bot」「项目做完了沉淀一下」「沉淀到本地工作流」「不要只发到网上」时使用。规定需求 → 方案 → 实现 → 审查验收 → 结项沉淀的角色、交接物、门禁和本地沉淀位置。
---

# 工程闭环 · 五 Bot 工作流

来源：`ai-workstation` 仓库 `docs/08-工程闭环.md`（ECC 五步 + Ponytail 最小改动 + Orca worktree 隔离），按本机实践收敛成 5 个 Orca Bot。

## 1. 全景

```mermaid
flowchart LR
  U[你：一句需求] --> P[① 规划 Bot]
  P -->|PLAN.md + 验收命令| G{你拍板}
  G -->|确认| B[② 实现 Bot]
  B -->|diff + 测试| R[③ 审查 Bot]
  R -->|无高风险| V[④ 验收 Bot]
  R -->|有问题| B
  V -->|命令 + 输出| L[⑤ 沉淀 Bot]
  V -->|失败| B
  L -->|Lessons / skill / push| U
```

## 2. 五个角色

| Bot | 对应步骤 | 输入 | 交出 | 门禁（不满足不交接） | 常用 skill / 命令 |
|---|---|---|---|---|---|
| ① 规划 | 接需求 + 方案 | 一句需求 | `PLAN.md`：目标、范围、不做、改动文件、验收命令 | 目标一句话；验收命令可复制执行；有两种解读时列出并选一 | `brainstorming`、`writing-plans`、`ecc-change-impact`、`/ecc-plan` |
| ② 实现 | 实现 | 已确认的 `PLAN.md` | 独立 worktree 里的最小 diff + 测试 | 先红后绿；只改计划内文件；Ponytail 阶梯走过一遍 | `test-driven-development`、`/ecc-tdd`、`systematic-debugging` |
| ③ 审查 | 审查 | diff | 问题清单（高 / 中 / 低）+ 结论 | 只读，不改代码；凭据、权限、钱、数据迁移必查 | `requesting-code-review`、`ecc-security-review`、`/ecc-review` |
| ④ 验收 | 验收 | 通过审查的 diff | 自测报告：命令 + 实际输出 + 正例 / 反例 / 边界 | 真实执行；未跑项标 `[UNVERIFIED]`；UI 用 cua-driver / ego-browser 实测 | `verification-before-completion`、`ecc-verification-loop`、`/ecc-verify` |
| ⑤ 沉淀 | 结项 | 验收报告 | 本地沉淀 + GitHub 推送 + 5 行汇报 | 第 4 节清单逐项打勾；推送后 `HEAD` 与远端一致 | `/ecc-learn`、`git-commit-push` |

规则：一个需求一个 worktree；同一时刻只有一个 Bot 写文件；③ 只报告不改；③ / ④ 退回时回到 ②，不跳步。

## 3. 交接契约

每个 Bot 结束时都用这 5 行交给下一个，写进聊天，并追加到项目 `PLAN.md` 对应步骤下：

```text
步骤：① 规划 / ② 实现 / ③ 审查 / ④ 验收 / ⑤ 沉淀
产物：<文件路径 / diff / 报告>
证据：<命令> → <关键输出>
未验证：<无 / 具体项 [UNVERIFIED]>
下一步：<交给哪个 Bot，做什么>
```

可以省步的情况沿用 `docs/08-工程闭环.md` 第 5 节：改错别字可省 ①②③，但 ④ 至少看一眼 diff；涉及钱、权限、数据迁移的需求一步都不能省。

## 4. 结项沉淀清单（⑤ 必做，本地优先，发布在后）

| # | 沉淀到哪 | 写什么 | 怎么写 |
|---|---|---|---|
| 1 | 项目 `PLAN.md` / `docs/` / 项目 `AGENTS.md` | 状态、验证数字、项目特有约定 | 改对应行，不新建平行文档 |
| 2 | 全局 Lessons `~/.config/opencode/AGENTS.md` 第 7 节 | 这次被纠正或踩坑的一条 `When X, do Y` | 只在 Lessons 顶部追加，不改上方守则 |
| 3 | 全局 skill `~/.config/opencode/skills/<id>/SKILL.md` | 第二次出现的流程（可复用的步骤） | 已有 skill 就改它；新建要写触发原话 |
| 4 | Orca Bot 记忆 `~/.orca/bots/<bot>/MEMORY.md` | 该角色下次要知道的事实（一行一条，带日期） | 由对应 Bot 自己写；不存凭据 |
| 5 | 测试 / 脚本 | 能机器检查的约束 | 新增用例必须先跑出正例 PASS、反例 FAIL |
| 6 | GitHub | 代码与文档 | 工作区干净后 `git push`，对比 `git rev-parse HEAD` 与 `git ls-remote origin refs/heads/<分支>` |
| 7 | 飞书 | 只在用户明确说「发我飞书」时 | 按全局 Lessons 的飞书参数发 |

第 1–5 项都在本机，没做完不进第 6 项。

## 5. 在 Orca 里用

```bash
orca bot list --json                       # 看 5 个 Bot 是否都在
orca bot set --bot '<名字>' --model magpie/commandcode-plan/deepseek/deepseek-v4.1-flash-ultrafast --effort max
orca bot chats --bot '<名字>' --json       # 看某个 Bot 的会话
```

Bot 统一跑 `opencode2` + `magpie/commandcode-plan/deepseek/deepseek-v4.1-flash-ultrafast` + Max。新建 5 个 Bot：在任一 Orca Bot 聊天里跑 `bash ~/.config/opencode/skills/engineering-loop/create-bots.sh`，会弹出 5 张卡片，你点「Create bot」后才生效（`orca bot create` 只能在 Bot 聊天里运行）。

## 6. 验收命令（④ 常用）

```bash
# 通用：按项目 package.json / Makefile 的 test、lint、build
python3 -m unittest discover -s ~/.agents/tests -v      # 改全局规则 / skill 后

# ai-workstation 仓库
bash -n bootstrap.sh verify.sh lib/*.sh scripts/*.sh
shellcheck -S error -x bootstrap.sh verify.sh lib/*.sh scripts/*.sh
./scripts/selftest.sh && ./verify.sh --static && ./scripts/e2e.sh --no-smoke
./scripts/check-secrets.sh .
```

## 7. 不做

- 不让两个 Bot 同时改同一个文件。
- 不把只在聊天里说过的经验当作「已沉淀」。
- 不在任何沉淀位置写凭据、个人 IP、chat_id。
- 不对外发消息、强推、删未备份内容；这些先停下问用户。
