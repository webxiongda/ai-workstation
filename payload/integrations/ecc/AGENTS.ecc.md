# ECC 工程纪律（ai-workstation 精选版）

> 来源：affaan-m/ECC（MIT）。只加载这页精简规则；完整规则按需读 `~/.config/opencode/rules/ecc/`。

## 工程闭环

1. **计划先行**：复杂改动先写目标、风险、验证方式，再动手。
2. **测试先行**：先写失败测试，再最小实现，最后重构。
3. **验证闭环**：build / typecheck / lint / test / security / diff review 缺一不可。
4. **安全审查**：认证、用户输入、密钥、API、支付 / 储值类改动必须过 security-review。
5. **上下文节制**：只加载当前阶段需要的 Skill；长会话在阶段边界 compact。
6. **复盘沉淀**：结项用 reqflow closeout / ECC learn 蒸馏，不把经验留在聊天框。

## 编码节制（Ponytail）

写代码前先过阶梯：**能删不写 → 复用现有 → 标准库 / 平台能力 → 已装依赖 → 一行 → 最小实现**。

- 不引入没人要求的新依赖、抽象、配置项；
- 不砍校验、错误处理、安全、无障碍；
- 非平凡逻辑留一个小测试；
- 审查时标出可删除的代码，但不要为了“简洁”删掉安全边界。

## 命令

```text
/ecc-plan  /ecc-tdd  /ecc-review  /ecc-security  /ecc-verify
/ecc-build-fix  /ecc-refactor  /ecc-e2e  /ecc-learn  /ecc-security-scan
/ponytail  /ponytail-review  /ponytail-audit
```

## 规则细则

```text
~/.config/opencode/rules/ecc/common/
~/.config/opencode/rules/ecc/typescript/
~/.config/opencode/rules/ecc/vue/
~/.config/opencode/rules/ecc/web/
```
