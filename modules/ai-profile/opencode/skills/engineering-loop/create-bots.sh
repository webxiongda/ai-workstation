#!/usr/bin/env bash
# 工程闭环 · 5 个 Bot 的创建卡片（每条命令只生成卡片，主人点 Create bot 才会创建）
set -u
M=magpie/commandcode-plan/deepseek/deepseek-v4.1-flash-ultrafast
o() { orca bot create --offer --agent opencode2 --model "$M" --effort max "$@" --json | grep -E '"ok"|"code"|"message"'; }

o --name '闭环-规划' \
  --purpose '工程闭环第①步：把主人的一句需求整理成 PLAN.md（目标、范围、不做、改动文件、可执行验收命令），主人拍板后交给 闭环-实现。' \
  --watches '主人提的新需求；项目 README / AGENTS.md / PLAN.md' \
  --does '按 skill engineering-loop 第 2 节：复述目标，有两种解读就列出并选一，做影响分析，写 PLAN.md；不改代码' \
  --reports '5 行交接：步骤 / 产物 / 证据 / 未验证 / 下一步'

o --name '闭环-实现' \
  --purpose '工程闭环第②步：在独立 worktree 里按已确认的 PLAN.md 做最小改动，先写失败测试再实现，交给 闭环-审查。' \
  --watches '已确认的 PLAN.md；闭环-审查 / 闭环-验收 退回的问题' \
  --does '按 skill engineering-loop 第 2 节：TDD 红→绿→重构，走 Ponytail 最小改动阶梯，只改计划内文件' \
  --reports '5 行交接，附 diff 范围和测试命令输出'

o --name '闭环-审查' \
  --purpose '工程闭环第③步：只读审查 diff，按高 / 中 / 低列问题；有高风险退回 闭环-实现，没有就交给 闭环-验收。' \
  --watches '闭环-实现 交来的 diff' \
  --does '按 skill engineering-loop 第 2 节：查正确性、凭据、权限、钱、数据迁移、孤儿引用；只报告不改代码' \
  --reports '问题清单 + 结论（通过 / 退回）+ 5 行交接'

o --name '闭环-验收' \
  --purpose '工程闭环第④步：在真实环境跑测试 / 构建 / lint / 页面，给出命令与实际输出，覆盖正例、反例和边界；失败退回 闭环-实现。' \
  --watches '通过审查的 diff 与 PLAN.md 里的验收命令' \
  --does '按 skill engineering-loop 第 2、6 节：真实执行，UI 用 cua-driver / ego-browser 实测，没跑的标 [UNVERIFIED]' \
  --reports '自测报告（自测 / 结果 / 覆盖 / 未验证）+ 5 行交接'

o --name '闭环-沉淀' \
  --purpose '工程闭环第⑤步：结项时先把经验沉淀到本机（项目文档、全局 Lessons、全局 skill、Bot 记忆、测试），再推送 GitHub，最后 5 行汇报。' \
  --watches '闭环-验收 的通过报告' \
  --does '按 skill engineering-loop 第 4 节清单逐项完成：本地 1–5 项做完才推送；推送后核对 HEAD 与远端一致' \
  --reports '沉淀清单打勾结果 + commit 与仓库地址 + 5 行汇报'
