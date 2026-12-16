# ECC 精选集成

上游：[affaan-m/ECC](https://github.com/affaan-m/ECC) · MIT · commit `bf100d56`

## 为什么不是全量

ECC 有 72 个 agents、328 个 skills、99 个 commands，还带 hooks / memory / AgentShield。全量装进 OpenCode 会带来三个问题：

1. **上下文通胀**：技能目录本身就会占用可观的上下文；
2. **规则冲突**：ECC 的 hooks / rules 与 ai-workstation 的交付铁律、reqflow 门禁可能互相覆盖；
3. **维护成本**：上游每周更新，全量跟随会把本项目变成 ECC 的镜像。

所以这里采用 **精选适配**：只取工程闭环最常用的 12 个 skills、10 个 agents、10 个 commands，并统一加 `ecc-` 前缀，避免覆盖现有能力。

## 选了什么

| 类型 | 内容 |
|---|---|
| Skills | coding-standards、backend-patterns、frontend-patterns、security-review、tdd-workflow、verification-loop、api-design、e2e-testing、strategic-compact、architecture-decision-records、codebase-onboarding、change-impact |
| Agents | planner、code-reviewer、security-reviewer、tdd-guide、build-error-resolver、refactor-cleaner、code-simplifier、e2e-runner、database-reviewer、a11y-architect |
| Commands | `/ecc-plan`、`/ecc-tdd`、`/ecc-review`、`/ecc-security`、`/ecc-verify`、`/ecc-build-fix`、`/ecc-refactor`、`/ecc-e2e`、`/ecc-learn`、`/ecc-security-scan` |
| Rules | `rules/common`、`typescript`、`vue`、`web` 作为按需参考，不默认注入 |

## 没选什么

- ECC 的 72 个 agents / 328 个 skills 全量目录；
- ECC 的 hooks 运行时（格式化、typecheck、通知、自动审批等）——与 OpenCode V2 的权限模型和现有插件容易冲突，默认不启用；
- ECC 的 memory / instincts / continuous-learning——reqflow 的项目记忆 + closeout 已覆盖主线；需要时再按上游文档单独开；
- ECC 的 `install.sh --target opencode`——它会按 ECC 的形状重写 `~/.config/opencode`，与本项目的 68 Skills / 18 Agents 冲突。

## 安装

由 `ai-workstation` 的 `bootstrap.sh` 调用 `scripts/install-integrations.py` 生成：

```bash
./bootstrap.sh --integrations-only --yes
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

## 升级

```bash
cd modules/ECC
git fetch --depth 1 origin main
git checkout origin/main
cd ../..
python3 scripts/install-integrations.py --root . --target-home "$HOME" --backup-dir "$HOME/.ai-workstation/backups/$(date +%Y%m%d-%H%M%S)" --ecc-only
```

升级前先看上游 `CHANGELOG.md`，并跑 `./scripts/selftest.sh`。

## 许可

ECC 代码与内容为 MIT；本目录只做适配与精选，不改变上游许可。
