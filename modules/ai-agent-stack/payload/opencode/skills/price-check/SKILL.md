---
name: price-check
description: 查商品最低价、询价、比价时用。触发原话：「帮我查下 XX 最低价格」「XX 现在多少钱」「帮我询价」「XX 双十一到手价」「XX 史低价」「哪个平台买 XX 最便宜」「帮我看看 XX 最低价」「XX 降价了吗」「顺带查下 XX 最低价」。
metadata:
  version: "1.0.0"
  date: "2026-11-07"
---

# 商品询价 / 最低价核查

把「多源比价 → 核实爆料条件 → 分层给价 → 剔除不可核验低价」固化成固定口径，避免每次询价只报一个页面标价。

## 铁律

- 只查价：**不登录、不下单、不代填账号**，绝不把任何凭据写进文件或脚本。
- 面向用户输出一律中文。
- 浏览器操作默认走 `ego-browser`：先跑 `ego-browser skill` 加载当版本指南，再写脚本。
- 一个用户目标只用**一个 TaskSpace**。用户追加商品时复用同一 space 的不同 Page，不新建 space；**上一轮脚本仍在后台占用页面时，不要对同一批 Page 并发 `goto`**。
- 价格分四层，结论只报可核验的那一层：页面标价 / 常规到手价 / 叠券极限价 / 不可核验价。
- 最低价必须带：配置、渠道、日期、优惠路径、是否已过期。缺任一项就降级为「参考」。

## 流程

### 1. 四路并行采集（一个脚本内跑完）

`KW` 为商品名，中文用 `encodeURIComponent`。

| 源 | URL 模板 | 拿什么 |
|---|---|---|
| 必应 | `https://cn.bing.com/search?q=<KW>%20最低价` | 官方价、各版本价格梯度、发布/首销信息 |
| 百度 | `https://www.baidu.com/s?wd=<KW>%20双十一%20最低价` | 商品卡页面价、导购文、低价攻略线索 |
| 什么值得买好价 | `https://search.smzdm.com/?c=faxian&s=<KW>&order=time` | **核心**：实时爆料、爆料时间、完整优惠路径、「N天新低」 |
| 慢慢买 | `https://s.manmanbuy.com/?key=<KW>` | 历史价格、`已结束/有效` 状态、历史新低 |

已知坑：

- 京东 PC 与移动搜索几乎都跳「京东验证」要求登录，**不作主源**；页面价从百度商品卡取。
- 慢慢买对 `encodeURIComponent` 后的中文会按 latin1 解出乱码 → 这路改用 ASCII 关键词（如 `Redmi+K+Pad+2`、`Pad9ProMax`），或原样中文不编码。
- smzdm 是 JS 渲染，`goto` 后必须 `waitForFunction(() => document.body && document.body.innerText.length > 80)` 再抓文本，否则 `document.body` 为 `null`。
- 必应偶发 25s 超时 → 用 `cn.bing.com`，`timeout` 提到 30000。
- **必搜商品名变体**：全称 / 简称 / 英文型号 / 无空格写法（如「小米平板 9 Pro Max」↔「Pad 9 Pro Max」↔「pad9promax」），否则漏掉最新爆料。
- smzdm 结果会混入同品牌其他型号（搜 `K Pad 2` 会混进 `Pad 2`、`Pad 2 SE`、`Pad 2 Pro` 的千元价）。**逐条核对标题里的型号与配置**，别把别款低价当成目标款。

### 2. 核实最低爆料

- 从好价列表提取最低几条的 `https://www.smzdm.com/p/<id>/`，打开详情核对：更新时间、渠道、完整优惠路径、是否标「过期 / 售罄」、有无订单截图、值率。
- **看评论区**：常有「多多抢券最低 XXXX」这类更低的实测价，单列为「网友实测」，不与官方爆料混为一谈。
- 用慢慢买交叉验证「历史新低」，并区分历史价（已结束）与当前价。

### 3. 剔除不可核验低价

B站 / 抖音「史低 XXXX 元」「叠券方案」「手慢无」类视频，出现以下特征即归为引流标题：播放量几十、简介无券明细、同一 UP 主批量发同类标题、报价与可比渠道价差距过大。**单独列出说明，绝不当作最低价**。

### 4. 输出

结论先行：一句话给最低价 + 配置 + 渠道 + 日期。随后 Markdown 表格，列为「渠道 / 配置 / 到手价 / 时间与条件」。最后固定风险提示：

- 最低价几乎都出现在入门配置，想要的版本要单独报。
- 叠券 / 国补 / 百亿补贴 / 红包缺一不可，缺一张券就到不了。
- 国补每人每品类一年一次，退货会消耗名额。
- 促销随时变动，下单前按券路径复核一遍。
- 说明数据来源与未能直读的渠道（如京东需登录）。

### 5. 收尾

`await task.finish({ keep: [] })`，只在最后一个脚本里调用一次，之后不再操作任何 Page。

## 可复用脚本骨架

替换 `KW` 与 `KW_ALIAS` 后直接喂给 `ego-browser nodejs`。

```js
const task = await taskSpace("查 " + KW + " 最低价"); // 首次创建；后续轮次用 taskSpace(<spaceId>)
console.log({ spaceId: task.spaceId });
const kw = encodeURIComponent(KW);
const targets = [
  ["bing", "https://cn.bing.com/search?q=" + kw + "%20%E6%9C%80%E4%BD%8E%E4%BB%B7"],
  ["baidu", "https://www.baidu.com/s?wd=" + kw + "%20%E5%8F%8C%E5%8D%81%E4%B8%80%20%E6%9C%80%E4%BD%8E%E4%BB%B7"],
  ["smzdm", "https://search.smzdm.com/?c=faxian&s=" + kw + "&order=time"],
  ["manmanbuy", "https://s.manmanbuy.com/?key=" + encodeURIComponent(KW_ALIAS)], // 用 ASCII 别名
];
const pages = [task.page("p1")];
for (let i = 1; i < targets.length; i++) pages.push(await task.newPage());
for (let i = 0; i < targets.length; i++) {
  const [name, url] = targets[i];
  const p = pages[i];
  try {
    await p.goto(url, { timeout: 30000 });
    try { await p.waitForFunction(() => document.body && document.body.innerText.length > 80, undefined, { timeout: 12000 }); } catch (e) {}
    const text = await p.evaluate((k) => document.body ? document.body.innerText.slice(0, k) : "(no body)", name === "smzdm" ? 6000 : 3500);
    console.log("=====", name, "|", await p.title(), "=====");
    console.log(text);
  } catch (e) { console.log("=====", name, "ERROR", String(e).slice(0, 200), "====="); }
}
console.log("PAGES", JSON.stringify(await Promise.all(pages.map(async p => [p.label, await p.url()]))));
```

第二轮核实：从 smzdm 页面 `evaluate` 提取含价格的 `a[href*="smzdm.com/p/"]`，打开详情页抓「更新时间 / 购买渠道 / 商品优惠 / 爆料原文 / 评论」，再用新页面补搜变体关键词与官方价。

## 多商品追加

用户说「顺带查下 YY」时：更新待办，复用同一 TaskSpace，用 `task.newPage()` 或复用已完成的 Page 再跑一遍四路。每个商品独立走完采集 → 核实 → 输出，最后统一收尾。

## 输出示例骨架

```
查到了，结论先行：**目前最低约 XXXX 元**（8+256，拼多多，11-03，含国补+V3券，有订单截图）。

| 渠道 / 配置 | 到手价 | 时间与条件 |
|---|---|---|
| ... | ... | ... |

说明：官方价 XXXX 起；国补常规到手约 XXXX；B站「XXXX 元」为引流标题，无可核验券明细，未计入。
```
