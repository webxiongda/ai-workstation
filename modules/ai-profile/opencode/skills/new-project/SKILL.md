---
name: new-project
description: 小程序外包项目立项并生成正式文件。用于用户说「立项、启动项目、开工、出合同、开发合同、报价单文件、生成 DOCX」时，先做需求解析与报价确认，再调用脚本产出「报价单 + 开发合同」两份 DOCX。只要一张报价表或微信话术不要文件时，用 quote skill。
---

# 白熊数字科技 · 项目启动全流程

> **数字口径唯一真源：[`quote/references/pricing-core.md`](../quote/references/pricing-core.md)**
> （单价表 / 模块表 / 三档公式 / 工期 / 付款节点 / 赠品 / 缺省假设）。本文件**不重复定义任何价格**，只讲编排流程。

## 依赖与路径

| 项 | 值 |
|---|---|
| 生成脚本 | `scripts/gen_docs.py`（本 skill 内置） |
| 运行要求 | **Python 3 标准库，零第三方依赖**，不需要 npm / pandoc / libreoffice |
| 默认输出目录 | `~/Desktop/白熊数字科技_工作模板/项目文件/`（自动创建） |
| 输出目录覆盖 | 环境变量 `BAIXIONG_OUTDIR` 或 `--outdir` |

自检：

```bash
python3 -V && echo "OK"
```

---

## 执行流程

### Step 1：解析需求

提取：**行业/场景**、**功能需求列表**、**端数**、**预算范围**、**客户称呼**、**甲方主体全称**。

- 信息不足 → 按 `pricing-core.md` §8 缺省假设
- **甲方主体全称缺失必须问**，不能拿简称糊弄（合同法律效力）

### Step 2：输出分析报告

```
📋 功能模块工时拆解
| # | 模块 | 工时 | 标价（元） | 备注 |
| **合计** | | **X天** | **¥XXXX** |

💰 三档报价
基础版 ¥XXXX / 标准版 ¥XXXX ⭐ / 完整版 ¥XXXX

📅 开发周期：约 XX 个工作日
（13 天固定开销 + 开发期 ceil(工时×0.6)，不含甲方确认等待）

📱 客户话术：...

📌 本次假设：...
```

> 数字全部取自 `pricing-core.md`，**此处不重算**。

### Step 2.5：用户确认闸门（强制，不可跳过）

落文件是**高风险不可逆操作**。执行 Step 4 前必须：

1. 回显关键项：工时合计、标价合计、三档价格、交付周期、赠品清单、付款档位、甲方主体全称
2. 明确询问：「以上确认无误请回复『确认』，我再生成文件」
3. **未收到明确确认，禁止执行 Step 4**

### Step 3：构造 JSON

所有数字为**纯数字**，不含逗号 / 符号 / 单位。

```jsonc
{
  // ── 文件与标题 ──
  "clientName":        "文件命名简称（2-6字，如：王老板美甲）",
  "projectTitle":      "项目全称（如：王老板美甲店微信小程序开发）",
  "industry":          "行业",

  // ── 合同法律主体【必填】──
  "clientLegalName":   "甲方主体全称（如：杭州某某美容有限公司）",
  "clientTaxId":       "甲方统一社会信用代码（18位，未知填「待补充」）",
  "contractNo":        "合同编号（如 BX-2026-0928-01）",
  "signDate":          "签署日期 YYYY-MM-DD",
  "workStartDate":     "工期起算日 YYYY-MM-DD（= 定金到账日 + 1 个工作日）",
  "deliverDate":       "预计交付日 YYYY-MM-DD",

  // ── 报价（口径见 pricing-core.md）──
  "modules": [
    { "name": "模块名", "days": 2, "price": 1000, "note": "" }
  ],
  "modulesTotal":      0,        // = Σ modules[].price，脚本会自动校准
  "basicPrice":        0,
  "standardPrice":     0,
  "premiumPrice":      0,
  "deliveryDays":      20,       // ≥ 13
  "features":          ["功能1", "功能2"],

  // ── 交付与商务条款【必填，与营销口径一致】──
  "sourceCodeDelivery": true,
  "maintenanceMonths": 3,
  "acceptanceCriteria": "按 PRD 功能清单逐项验收，交付后 5 个工作日内未提出书面异议视为通过",
  "changeOrderRule":   "超范围需求按 ¥500/人天计费，需书面确认后开工",
  "invoiceRule":       "每笔款到账后 5 个工作日内开具增值税普通发票",

  "wechatMsg":         "您好！已为您整理了……"
}
```

**字段取值来源**：`modules` / 三档价 / `deliveryDays` → `pricing-core.md`；
`maintenanceMonths` → `pricing-core.md` §7 赠品清单；
付款档位由脚本按 `standardPrice` 自动判定，**不要手填**。

### Step 4：生成文档

```bash
SCRIPT_DIR=~/.agents/skills/new-project/scripts
[ -f "$SCRIPT_DIR/gen_docs.py" ] || { echo "ERROR: 未找到 gen_docs.py，已中止"; exit 1; }

cat > /tmp/proj.json << 'EOF'
{ ...JSON 内容... }
EOF

python3 "$SCRIPT_DIR/gen_docs.py" --file /tmp/proj.json
rm -f /tmp/proj.json     # 含客户敏感信息，不留痕
```

参数：

| 参数 | 说明 |
|---|---|
| `--file <path>` | 从文件读 JSON（**推荐**，避开引号 / `$` / 反引号问题） |
| `<json字符串>` | 直接传 JSON，需单引号包裹 |
| `--outdir <dir>` | 覆盖输出目录 |
| `--allow-warnings` | 允许带警告继续（如三档价未填全） |

### Step 5：自检（脚本已内置并强制执行）

`gen_docs.py` 生成前会跑 7 项校验，**任一失败即中止且不产生任何文件**：

| # | 检查 | 级别 |
|---|---|---|
| 1 | `modules` 非空 | 错误 |
| 2 | `Σ modules[].price == modulesTotal` | 不一致→警告并自动采用逐行合计 |
| 3 | `standardPrice >= 标价合计` | 错误 |
| 4 | `standardPrice >= ¥1999`（最低报价） | 错误 |
| 5 | `deliveryDays >= 13` | 错误 |
| 6 | `clientLegalName` 非空 | 错误 |
| 7 | 无 `XX` / `TODO` / `待定` 占位符 | 错误（`clientTaxId` 除外，该字段合法含 X） |

另有警告项：三档价未填全、税号未填 —— 需加 `--allow-warnings` 才继续。

### Step 6：报告结果

脚本会打印两个文件的绝对路径。告知用户路径，并可 `open ~/Desktop/白熊数字科技_工作模板/项目文件/` 打开目录。

---

## 注意事项

1. **合同甲方必须是主体全称**，不能是「王老板美甲」—— 法律上无效
2. 营销渠道（小红书 / 闲鱼）承诺的「源码交付 + 3 个月维护」**已自动写入合同**第五、六、八条
3. 第三方费用（微信认证 / 短信 / 服务器 / 域名 / 备案）由甲方承担，写进合同报价单第六节
4. 交付日期写「预计」，并附「不含甲方确认等待时间」条款
5. `wechatMsg` 口语化，含推荐套餐 + 赠品 + 明确 CTA，结尾 1 个 emoji
6. 客户未给姓名时，`clientName` 用行业名（如「美甲店客户」），但 `clientLegalName` 仍需追问
