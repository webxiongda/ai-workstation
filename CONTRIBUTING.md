# Contributing

> 欢迎改文档、修脚本、加模块。这个仓库的原则是：**聚合，不复制；可验证，可回滚。**

---

## 1. 可以改什么

| 类型 | 位置 | 说明 |
|---|---|---|
| 文档 | `README.md` / `docs/` | 纠错、补图、补排错 |
| 编排 | `bootstrap.sh` / `verify.sh` | 新参数、新检查 |
| 自测 | `scripts/selftest.sh` | 新正例 / 反例 |
| 桥接 | `payload/skills/` | 新 Skill / 模板 |
| 内置模块 | `modules/*` | 一般不改；更新快照时同步 `UPSTREAM.md` |

> `modules/` 是源码快照，不再使用 submodule；更新时从上游复制对应目录。

---

## 2. 本地开发

```bash
git clone https://github.com/webxiongda/ai-workstation-full.git
cd ai-workstation-full

./bootstrap.sh --help
./scripts/selftest.sh
./verify.sh --static
```

只跑文档 / 脚本，不需要真装 GUI：

```bash
AI_WORKSTATION_TARGET_HOME=/tmp/ws-test \
AI_WORKSTATION_STATE_HOME=/tmp/ws-state \
./bootstrap.sh --dry-run --yes
```

---

## 3. 提交前检查

```bash
bash -n bootstrap.sh verify.sh scripts/*.sh
shellcheck -S error -x bootstrap.sh verify.sh scripts/*.sh
./scripts/selftest.sh
./verify.sh --static
```

- 任何一项失败，不要提交；
- 改文档也要跑 `selftest.sh`（它会检查 README 的 docs 链接）；
- 改 `bootstrap.sh` 的参数，必须同步更新 README 和 `docs/01-快速开始.md`。

---

## 3.5 ECC / Ponytail 改动

- 只改精选清单：`payload/integrations/ecc/selection.json`；
- 不直接改 `modules/ECC` / `modules/ponytail`（上游）；
- 改完跑：

```bash
./scripts/selftest.sh
./verify.sh --integrations-only
```

- 新增 ECC 资产时，同步更新 `payload/integrations/ecc/README.md`、`docs/14-ECC-Ponytail-最佳方案.md` 和 `verify.sh` 的数量检查；
- 不运行 ECC 的 `install.sh --target opencode`，它会重写全局配置。

---

## 4. 更新内置模块

```bash
# 1. 从上游取目标 release / commit
# 2. 只复制需要的目录到 modules/<name>/
# 3. 更新 modules/<name>/UPSTREAM.md
./scripts/selftest.sh
./verify.sh --static
git add modules/<name>
git commit -m "chore: 更新 <name> 快照到 <commit>"
```

一次只更新一个；说明里写清旧 commit → 新 commit。

---

## 5. 文档风格

- 中文；命令 / 路径 / 代码保持英文；
- 讲解顺序：Mermaid 图 → 表格 → 代码块 → 短句；
- 路径用占位符：`<project>` / `<你>` / `<时间戳>`；
- 不写「应该没问题」「大概可以」；
- 新章节要加进 README 的目录表。

---

## 6. 提交信息

中文 Conventional Commits：

```text
feat: 增加 --terminal-only 模式
fix: 修复内置模块缺失时 dry-run 报错
docs: 补充 reqflow 门禁说明
chore: 更新内置模块快照
```

---

## 7. PR 检查清单

- [ ] 描述里写了「改了什么 / 为什么 / 怎么验证」
- [ ] `./scripts/selftest.sh` 退出码 0
- [ ] `./verify.sh --static` 无 FAIL
- [ ] 没有凭据、个人路径、IP、chat_id
- [ ] 文档链接可点
- [ ] 涉及内置模块的，快照与 UPSTREAM.md 已提交

---

## 8. 安全

- 不提交密码 / Token / 私钥 / `.env`；
- 测试 fixture 用假值，并拆开拼接避免被扫描器误报；
- 公开仓库前跑 `./scripts/check-secrets.sh .`；
- 发现凭据泄漏：先轮换，再清历史，不要只删文件。

---

## 9. License

提交即表示同意以 MIT 许可证发布你的贡献。
