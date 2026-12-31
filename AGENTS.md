# AGENTS.md · ai-workstation 仓库规则

> 这份文件约束「在这个仓库里干活的 Agent」。
> 全局规则仍在 `~/.config/opencode/AGENTS.md`；这里只写本仓库特有的约定。

---

## 1. 仓库定位

`ai-workstation` 是**聚合编排层**，不是三个项目的复制品：

| 目录 | 是什么 | 能不能直接改 |
|---|---|---|
| `modules/terminal-setup` | 内置源码快照 | ❌ 不改；从上游更新快照 |
| `modules/ai-agent-stack` | 内置源码快照 | ❌ 不改；从上游更新快照 |
| `modules/ECC` | 内置源码快照 | ❌ 不改；从上游更新快照 |
| `modules/ide-config` | 本仓库维护的可选模块（原 mac-ide-config 已并入，无上游） | ✅ 可改；改后跑 `modules/ide-config/tests/run.sh` |
| `bootstrap.sh` / `verify.sh` | 本仓库编排逻辑 | ✅ 可改 |
| `docs/` / `README.md` | 本仓库指南 | ✅ 可改 |
| `payload/` | 本仓库自己的模板 / 桥接 | ✅ 可改 |

**铁律：除 `modules/ide-config` 外，不要直接编辑 `modules/` 里的文件。**
需要改上游时，去上游仓库改、提交、推送，再回本仓库更新源码快照。

---

## 2. 改动前先做

1. 读 `README.md` 和 `docs/00-全景.md`，确认改动属于哪一层；
2. 看 `git status`，不要把别人的未提交改动一起带上；
3. 涉及安装逻辑，先在临时 HOME 里跑：

```bash
AI_WORKSTATION_TARGET_HOME=/tmp/ws-test \
AI_WORKSTATION_STATE_HOME=/tmp/ws-state \
./bootstrap.sh --config-only --yes --no-verify
```

---

## 3. 交付前必须跑

```bash
bash -n bootstrap.sh verify.sh lib/*.sh scripts/*.sh
shellcheck -S error -x bootstrap.sh verify.sh lib/*.sh scripts/*.sh   # 已安装时
./scripts/selftest.sh
./verify.sh --static
./scripts/e2e.sh --no-smoke   # 改安装 / 卸载逻辑时
./modules/ide-config/tests/run.sh   # 改 ide-config 时（selftest 在 macOS 上也会跑它）
```

- 任何一项失败，不得声称「完成」；
- 改文档也要跑 `selftest.sh`，因为它会检查 README 的 docs 链接；
- 改了 `bootstrap.sh` 的参数，必须同步 `README.md`、`docs/01-快速开始.md`、`docs/13-模块索引.md`。

---

## 4. 文档规则

- 面向用户的输出一律中文；
- 讲解优先「Mermaid 图 → 表格 → 代码块 → 短句」；
- 一个新概念先给图，再给表，最后给命令；
- 命令必须可复制、可执行；
- 不写「应该没问题」「大概可以」这类不可验证的话；
- 文档里的路径用占位符（`<project>` / `<你>`），不写本机绝对路径。

---

## 5. 安全红线

| 禁止 | 正确做法 |
|---|---|
| 把密码 / Token / 私钥写进仓库 | 环境变量 / keychain / `{env:NAME}` |
| 把个人 IP / chat_id / 服务器写进文档 | 占位符；个人值放 `AGENTS.local.md` |
| 直接改 `modules/` 内容 | 从上游更新快照 |
| 在仓库里放 `.env` | 放本机，仓库只放 `.env.example` |

提交前跑：

```bash
./scripts/check-secrets.sh .
```

---

## 6. 提交信息

中文 Conventional Commits：

```text
feat: 增加 --terminal-only 模式
fix: 修复内置模块缺失时 dry-run 报错
docs: 补充工程闭环说明
chore: 更新内置模块快照
```

一次提交只做一件事；涉及内置模块快照的提交，在正文里写清从哪个 commit 到哪个 commit。

---

## 7. 内置模块更新流程

```bash
# 从上游取目标 release / commit，只复制需要的目录到 modules/<name>/
# 更新 modules/<name>/UPSTREAM.md
./scripts/selftest.sh
./verify.sh --static
git add modules/<name>
git commit -m "chore: 更新 <name> 快照到 <commit>"
```

一次只更新一个模块，出问题好回滚。

---

## 7.5 ECC + Ponytail 集成规则

- **ECC 不全量安装**：`payload/integrations/ecc/selection.json` 是唯一清单；新增 / 删除资产必须同步文档和 selftest；
- 生成物（`ecc-*` agents / commands、`AGENTS.ecc.md`、`opencode.json` 条目）由 `scripts/install-integrations.py` 生成，不手改；
- **Ponytail 是默认编码约束**：最小完整改动，能删不写、能复用不新建；不砍校验、错误处理、安全、无障碍；
- AgentShield 固定 `ecc-agentshield@1.6.0`；升级版本必须改 `scripts/security-scan.sh` 并跑 selftest；
- **不要运行 ECC 的 `install.sh --target opencode`**：它会按 ECC 的形状重写全局配置，与本项目冲突；
- 改 ECC 集成后必须跑：
  ```bash
  ./scripts/selftest.sh
  ./verify.sh --integrations-only
  ```

---

## 8. 禁止事项

- 不在仓库里保存任何真实凭据；
- 不把 `~/.config/opencode/AGENTS.local.md` 提交；
- 不删除 `modules/` 下的内置模块目录；
- CI 不依赖 submodule；所有模块已内置，selftest 可直接跑；
- 不在未验证的情况下改 `verify.sh` 的通过标准。

---

## 9. 汇报格式

完成任务后用 5 行内汇报：

```text
改了什么：...
为什么：...
验证：<命令> → <结果>
未验证：<无 / 具体项>
风险：<无 / 需要人确认的点>
```
