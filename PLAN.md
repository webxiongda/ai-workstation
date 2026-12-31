# PLAN · ai-workstation 路线图

> 最后更新：2026-12-31

---

## 当前状态

| 项 | 状态 | 验证 |
|---|---|---|
| 四层编排 `bootstrap.sh` | ✅ 完成 | `--dry-run` / `--integrations-only` / selftest |
| 四层验证 `verify.sh` | ✅ 完成 | `--static` / `--integrations-only` |
| 15 章指南 | ✅ 完成 | README 链接检查 |
| ECC 精选 12/10/10 | ✅ 完成 | `--integrations-only` + selftest |
| Ponytail 常驻插件 | ✅ 完成 | `opencode.json` 插件注册 + selftest |
| AgentShield 包装 | ✅ 完成 | `scripts/security-scan.sh` + 假 agentshield 测试 |
| 仓库自测 | ✅ 完成 | `scripts/selftest.sh`：PASS 81 / FAIL 0 |
| 端到端验收 | ✅ 完成 | `scripts/e2e.sh --no-smoke`：PASS 75 / FAIL 0 / SKIP 1（本机） |
| 全量验证 | ✅ 完成 | `./verify.sh`：PASS 33 / WARN 0 / FAIL 0 |
| 换机迁移（一键备份 / 导入） | ✅ 完成 | `./export.sh`；`bootstrap.sh --personal-only`；mac-setup 44 / ai-profile 41 个沙箱用例 |
| CI（shellcheck + selftest） | ✅ 完成 | GitHub Actions |
| 内置模块快照 | ✅ 完成 | `modules/*/UPSTREAM.md` |
| 推送私有 GitHub 仓库 | ✅ 完成 | https://github.com/webxiongda/ai-workstation |
| 公开仓库脱敏 | ✅ 完成 | 私有值走 `~/.config/ai-workstation/private.tsv` 占位符；selftest 扫个人标识 |

---

## v1.0（当前）

- [x] terminal-setup / ai-agent-stack / ECC / ponytail 四模块内置（无 submodule）
- [x] 统一安装入口，支持分层安装
- [x] 统一验证入口
- [x] 正例 + 反例自测
- [x] 15 章中文指南
- [x] 安全扫描
- [x] 私有 GitHub 仓库
- [x] ECC 精选 + Ponytail 常驻插件 + AgentShield
- [x] 本机安装 ECC 精选 + Ponytail，并跑通 `verify.sh` / `selftest.sh`
- [x] 并入 mac-ide-config 为 `modules/ide-config`（2026-12-31）

## v1.1 换机一键迁移（2026-12-31）

| 步骤 | 验证方式 | 状态 |
|---|---|---|
| 并入 mac-setup 为 `modules/mac-setup`（Brewfile / 应用 / Node·npm·uv / dotfiles，复制代替软链） | `modules/mac-setup/tests/run.sh` | ✅ PASS 44 |
| 新增 `modules/ai-profile`（全局规则 / 全部 Skills / 子代理 / 个人设置 / `~/.agents` 自测，私有值占位符） | `modules/ai-profile/tests/run.sh` | ✅ PASS 41 |
| 新增 `./export.sh` 一键备份 | 本机实跑：三模块导出 + 凭据扫描 | ✅ |
| `bootstrap.sh` 默认导入个人配置；`--personal-only` / `--no-personal` / `--no-ide` | selftest 8.8 + e2e 第 2 节；临时 HOME 往返后 AGENTS.md / 70 个 Skills / .zshrc 与本机逐字节一致 | ✅ |
| `verify.sh --personal-only` | 本机 PASS 10；空 HOME 反例按预期失败 | ✅ |
| ECC 子代理 model 跟随主模型（修复重跑 `--integrations-only` 后全局自测失败） | `python3 -m unittest discover -s ~/.agents/tests` | ✅ |
- [ ] 新机 / 虚拟机跑一次全量 GUI 安装（当前只在本机验证了已有 GUI 状态；个人层已在临时 HOME 验证）

---

## v1.1（下一步）

- [ ] 在 2 个真实需求上验证 ECC / Ponytail 的收益（代码量、返工、审查发现）
- [ ] 把 AgentShield 加进 CI（可选 job，固定版本）
- [ ] 英文 README（面向国际读者）
- [ ] GitHub Pages 展示页（架构图 + 快速开始）
- [ ] `docs/` 增加「一个需求的完整录屏 / 截图」
- [ ] `bootstrap.sh` 增加 `--only=<module>` 统一参数
- [ ] `verify.sh` 增加 JSON 输出，方便 CI 消费
- [ ] 增加 `scripts/doctor.sh`：一键收集排错信息

---

## v1.2（可选）

- [ ] 增加 Skill 管理前端（浏览 / 开关本地 Skills）
- [ ] 支持 Linux（terminal-setup 已支持 Debian / WSL；stack 目前 macOS 为主）
- [x] GitHub Actions 直接跑完整 selftest（无 submodule）

---

## 已知限制

| 限制 | 说明 |
|---|---|
| 内置模块更新 | 需要从上游复制快照并更新 UPSTREAM.md，不自动跟随 |
| ECC 只做精选 | 12/10/10，不启用 328 Skills / 72 Agents / hooks / memory；需要时 P2 单独评估 |
| Ponytail 是插件 | 依赖本地 `modules/ponytail/.opencode/plugins`；仓库移动后需重跑 `--integrations-only` |
| macOS 优先 | ai-agent-stack 的 GUI 安装只支持 macOS |
| 私有值要手动带走 | `private.tsv` 不入库；新机器没有它时规则里保留 `{{PRIVATE:KEY}}` 占位符 |
| 部分应用无 cask | 见 `modules/mac-setup/apps/manual-apps.md`，需要手动装 |
| 真实安装未在本仓库 CI 覆盖 | CI 只跑语法 / 文档 / 安全；GUI 安装需桌面环境 |
| 版本会漂移 | 模块版本以 `modules/*/UPSTREAM.md` 和各自 `--version` 为准 |

---

## 验收标准

- `./scripts/selftest.sh` 退出码 0；
- `./verify.sh` 没有 `FAIL`；
- `README.md` 的 docs 链接全部存在；
- 仓库无明文凭据 / 个人路径；
- 内置模块快照可复现。
