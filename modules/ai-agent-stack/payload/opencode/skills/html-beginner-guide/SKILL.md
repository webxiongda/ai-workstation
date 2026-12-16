---
name: html-beginner-guide
description: 把 AI 长篇大论的技术解释，重写成小白也能看懂的自包含 HTML 单页（生活比喻 + 分步图 + 名词人话对照）。当用户说"AI 讲的东西太多了"、"小白都能懂"、"通俗解释"、"给我生成一个这种 HTML"、"把上面那段整理成 HTML"、"看不懂，换个说法"、"讲解这个项目 / 技术点"时使用。产出是 html-beginner-*.html。
---

# 小白版 HTML 讲解生成器

## 这个 skill 解决什么问题

AI 的解释**信息全但结构烂**：术语堆叠、没有视觉锚点、读完记不住。
本 skill 把它**重写成一张网页**：先给一句话结论，再给生活比喻，再给图，最后才给术语。

**和 `html-diagram-teach` 的区别**（别选错）：

| | `html-diagram-teach` | 本 skill |
|---|---|---|
| 目标读者 | 已懂技术，要快速回忆 | 完全小白 |
| 主体 | 图形（文字只当标签） | **人话** + 图形辅助 |
| 文字预算 | 中文 ≤25%，段落 ≤60 字 | 允许成句，但每段 ≤ 80 字且必须有图 |
| 术语 | 直接用 | **先人话后术语**，必须给对照 |

> 用户说「图解 / 画个图」→ 用 `html-diagram-teach`。
> 用户说「讲的东西太多 / 小白看不懂」→ 用本 skill。

---

## 硬性规则

### 1. 每个术语第一次出现，必须"人话→术语"双写

```
✅ 数据库里一张表 = 一个 Excel 表（术语：Table）
❌ 数据以 Table 形式持久化
```

术语第一次出现时用 `<span class="jargon" data-real="Table">一张表</span>` 标记，页面底部自动生成"名词小抄"。

### 2. 每章必须有 1 个视觉锚点

不是每章都配图，而是每章至少有一个**非纯文字**的块：图、比喻卡、对比表、步骤条。纯文字章节 = 不合格。

### 3. 段落长度 ≤ 80 字，单章 ≤ 4 段

超了就拆成列表或图。

### 4. CSS 类名必须带作用域前缀（血的教训）

**裸写通用类名 `.c1{}` `.c2{}` 会跨章节误命中**，导致整块布局位移重叠。
本仓库 `中州养老-项目脉络与启动图解.html` 就因此让第 2/3/4 章卡片叠在一起。

规矩：
- 图形内部定位类：`.loop .cn.c1{}`，**禁止**裸写 `.c1{}`
- 章节配色类：`.ch.k2{}`，**禁止**用 `.ch.c2{}` 这种与图形类同名的写法
- 命名空间约定：章节用 `k1~k9`，环形节点用 `cn`，楼层用 `fl`，管道节点用 `pn`

### 5. 自包含

单个 HTML，内联 `<style>`，**零外部依赖**：无 CDN、无图片、无外链字体、无 `<script>`。

### 6. 响应式

必须有 `@media (max-width:640px)` 断点，且窄屏下不出现横向滚动。

---

## 强制工作流程

1. **先提取骨架**：从原始解释里抓出 3–6 个「必须记住的点」，写下来
2. **给每个点选一个比喻**（见表），比喻优先于术语
3. **画图**：按下面的元件库拼
4. **写 HTML**
5. **跑自测脚本**，不达标就改
6. **浏览器实测**：三档视口测重叠，`open` 打开

---

## 常用比喻对照表

| 技术概念 | 生活比喻 | 视觉元件 |
|---|---|---|
| main 方法 / 启动类 | 总电闸 | 点火卡 |
| Maven 多模块 | 一栋楼的楼层 | 竖向楼 |
| 依赖注入 | 插线板供电 | 管道 |
| 请求生命周期 | 快递从下单到签收 | 环形闭环 |
| 过滤器 / 拦截器 | 小区门禁 | 关卡条 |
| 数据库表 | Excel 表格 | 表格 |
| 缓存 | 手边的小本子 | 侧栏对照 |
| 事务 | 要么全办成，要么全撤销 | 天平 |
| 分层架构 | 餐厅：点菜员 / 厨师 / 仓库 | 竖向楼 |
| 定时任务 | 闹钟 | 环形闭环 |
| 权限校验 | 工牌刷卡 | 分流枢纽 |
| 前端 / 后端 | 前台接待 / 后台档案室 | 双栏对照 |

---

## 图形元件库

> 全部纯 CSS，零图片。**类名已带作用域前缀，直接抄，别改前缀。**

### 一句话结论卡（每页第一个块，必用）

```css
.tldr{background:linear-gradient(135deg,#2980b9,#6c5ce7);color:#fff;border-radius:14px;padding:20px 22px}
.tldr .tag{font-size:11.5px;letter-spacing:2px;opacity:.85}
.tldr .say{font-size:19px;font-weight:800;margin-top:6px;line-height:1.5}
.tldr .say b{background:rgba(255,255,255,.22);border-radius:5px;padding:1px 7px}
```

### 比喻卡（人话 → 术语）

```css
.meta{display:flex;align-items:center;gap:14px;background:#fff8e1;border:2px dashed #fdcb6e;border-radius:12px;padding:14px 16px}
.meta .emo{font-size:30px;line-height:1}
.meta .txt{font-size:14px;color:#7f6014;line-height:1.65}
.meta .txt b{color:#b5761a}
```

### 竖向楼（分层 / 模块）

```css
.tower{display:flex;flex-direction:column;gap:5px}
.tower .roof{height:12px;background:linear-gradient(90deg,#00b894,#3498db,#a29bfe);border-radius:7px 7px 0 0}
.tower .base{height:10px;background:#2d3436;border-radius:0 0 6px 6px}
.tower .fl{display:flex;border-radius:8px;overflow:hidden;box-shadow:0 2px 5px rgba(0,0,0,.08)}
.tower .fl-l{width:150px;flex:none;display:flex;flex-direction:column;align-items:center;justify-content:center;color:#fff;padding:8px 6px;font-size:11px;text-align:center}
.tower .fl-l b{font-size:12.5px}
.tower .fl-r{flex:1;background:#fbfcfd;padding:8px 11px;display:flex;align-items:center;gap:6px;flex-wrap:wrap}
```

### 横向管道（步骤 / 流程）

```css
.pipe{display:flex;align-items:center;justify-content:center;flex-wrap:wrap;gap:2px}
.pipe .pn{width:104px;text-align:center}
.pipe .pn .ring{width:52px;height:52px;border-radius:50%;margin:0 auto 6px;display:flex;align-items:center;justify-content:center;font-size:14px;font-weight:800;color:#fff}
.pipe .pn b{font-size:11.5px;display:block}
.pipe .pn span{font-size:10px;color:#7f8c8d;display:block;font-family:"SF Mono",Menlo,monospace}
.pipe .pa{width:30px;height:2px;background:#b2bec3;position:relative;margin-bottom:22px;flex:none}
.pipe .pa::after{content:"";position:absolute;right:-1px;top:-4px;border:5px solid transparent;border-left-color:#b2bec3;border-right:0}
```

### 环形闭环（循环 / 请求往返）

```css
.loop{width:200px;height:200px;position:relative;flex:none}
.loop .ring-o{position:absolute;inset:0;border:3px dashed #3498db;border-radius:50%}
.loop .cn{position:absolute;width:64px;height:64px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-size:10.5px;font-weight:700;color:#fff;text-align:center;line-height:1.25;padding:4px}
/* ⚠️ 必须带 .loop .cn 前缀，裸写 .c1 会误伤其他章节 */
.loop .cn.c1{top:-6px;left:50%;transform:translateX(-50%);background:#2980b9}
.loop .cn.c2{right:-6px;top:50%;transform:translateY(-50%);background:#a29bfe}
.loop .cn.c3{bottom:-6px;left:50%;transform:translateX(-50%);background:#00b894}
.loop .cn.c4{left:-6px;top:50%;transform:translateY(-50%);background:#fd79a8}
```

### 关卡条（鉴权 / 校验链）

```css
.gates{display:flex;flex-direction:column;gap:6px}
.gates .gt{display:flex;align-items:center;gap:9px;border-radius:8px;padding:7px 11px;font-size:11.5px;border:1.5px solid}
.gates .gt b{font-family:"SF Mono",Menlo,monospace;font-size:11px}
.gates .gt span{font-size:10.5px;color:#636e72;margin-left:auto}
.gates .g-pass{background:#e8f8f5;border-color:#00b894}
.gates .g-auth{background:#eaf2fd;border-color:#3498db}
.gates .g-meth{background:#f3f0ff;border-color:#a29bfe}
.gates .g-orm{background:#fff8e1;border-color:#fdcb6e}
```

### 双栏对照（前端 vs 后端 / 之前 vs 之后）

```css
.duo{display:flex;gap:14px;flex-wrap:wrap}
.duo .side{flex:1;min-width:230px;border:2px solid #dfe6e9;border-radius:12px;padding:12px;background:#fbfcfd}
.duo .side.a{border-color:#74b9ff}
.duo .side.b{border-color:#fd79a8}
.duo .side h4{font-size:12.5px;margin-bottom:8px;display:flex;align-items:center;gap:7px}
.duo .side .row{border-radius:6px;padding:6px 10px;font-size:11.5px;color:#fff;margin-bottom:5px;display:flex;justify-content:space-between}
```

### 错误 / 正确对照

```css
.pair{display:flex;gap:12px;flex-wrap:wrap;margin-top:10px}
.pair .box{flex:1;min-width:240px;border-radius:10px;padding:11px 13px;font-size:12.5px;border:2px solid}
.pair .box.wrong{background:#fff5f5;border-color:#fd79a8;color:#c2185b}
.pair .box.right{background:#e8f8f5;border-color:#00b894;color:#00695c}
.pair .box b{display:block;margin-bottom:5px}
```

### 名词小抄（页尾表格，字段多且规整时用）

```css
.gloss{width:100%;border-collapse:collapse;font-size:12px;background:#fff;border-radius:10px;overflow:hidden}
.gloss th{background:#2d3436;color:#fff;font-weight:600;padding:8px 11px;text-align:left}
.gloss td{padding:8px 11px;border-top:1px solid #eef2f5;vertical-align:top}
.gloss td:first-child{font-family:"SF Mono",Menlo,monospace;color:#2980b9;white-space:nowrap}
```

### 自测题（页尾，可折叠）

```css
.quiz{display:flex;flex-direction:column;gap:8px}
.quiz details{background:#fff;border:1.5px solid #dfe6e9;border-radius:9px;padding:9px 12px;font-size:12.5px}
.quiz summary{cursor:pointer;font-weight:700;color:#1a5276}
.quiz details p{margin-top:7px;color:#48596a;border-left:3px solid #00b894;padding-left:9px}
```

### 章节卡片 + 标签 + 代码

```css
.wrap{max-width:960px;margin:0 auto}
.ch{background:#fff;border-radius:14px;padding:20px 22px;margin-bottom:18px;box-shadow:0 2px 12px rgba(0,0,0,.05);border-top:4px solid #2980b9}
/* ⚠️ 配色类用 k2~k6，禁止用 .ch.c2（会和环形节点 .cn.c2 混淆） */
.ch.k2{border-top-color:#00b894}.ch.k3{border-top-color:#3498db}
.ch.k4{border-top-color:#a29bfe}.ch.k5{border-top-color:#fd79a8}
.ch.k6{border-top-color:#e17055}
.ch h2{font-size:18px;color:#1a5276;display:flex;align-items:center;gap:9px;margin-bottom:10px}
.ch .step{width:26px;height:26px;border-radius:50%;background:#2980b9;color:#fff;display:flex;align-items:center;justify-content:center;font-size:13px;font-weight:800;flex:none}
.k2 .step{background:#00b894}.k3 .step{background:#3498db}
.k4 .step{background:#a29bfe}.k5 .step{background:#fd79a8}.k6 .step{background:#e17055}
.ch p{font-size:13.5px;color:#48596a;margin-bottom:10px;line-height:1.75}
.ch code{background:#f1f4f6;border-radius:4px;padding:1px 5px;font-family:"SF Mono",Menlo,monospace;font-size:12px;color:#c2185b}
.jargon{background:#eaf2fd;border-bottom:2px dotted #3498db;cursor:help;padding:0 2px}
.code{background:#2d3436;border-radius:10px;overflow:hidden;margin-top:12px}
.code .hd{background:#222a2e;color:#9aa5ab;font-size:11.5px;padding:6px 13px;font-family:"SF Mono",Menlo,monospace;border-bottom:1px solid #3c464b}
.code pre{margin:0;padding:12px 14px;overflow-x:auto;font-family:"SF Mono",Menlo,monospace;font-size:12px;line-height:1.75;color:#dfe6e9}
```

---

## 页面骨架

```html
<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>小白版 · <主题></title>
<style>
/* 公共部分：reset / body / .wrap / .ch / 元件库 */
@media (max-width:640px){ /* 必须：窄屏降列、字号回退 */ }
</style>
</head>
<body>
<div class="wrap">

  <div class="tldr">
    <div class="tag">一句话说清</div>
    <div class="say">…<b>关键词</b>…</div>
  </div>

  <section class="ch">
    <h2><span class="step">1</span>这一章的问题</h2>
    <div class="meta"><div class="emo">📦</div><div class="txt">它就像<b>快递柜</b>：…</div></div>
    <p>…（≤80 字）</p>
    <!-- 图形 -->
  </section>

  <!-- 更多章节 -->

  <section class="ch k6">
    <h2><span class="step">N</span>名词小抄</h2>
    <table class="gloss">…</table>
  </section>

  <section class="ch">
    <h2><span class="step">N+1</span>三秒自测</h2>
    <div class="quiz"><details><summary>问题？</summary><p>答案</p></details></div>
  </section>

</div>
</body>
</html>
```

---

## 输出要求

- **目录**：优先与用户当前项目同目录（用户说"生成一个这种 HTML"通常指放在原文件旁边）；
  无明确上下文时用 `~/.omp/docs/<YYYY-MM-DD>/`
- **文件名**：`<项目>-小白版图解.html`
- **生成后**：`open <绝对路径>`，并在浏览器里实测重叠与响应式

---

## 自测脚本

```bash
python3 - "$1" <<'PY'
import re,sys
from html.parser import HTMLParser
src=open(sys.argv[1],encoding='utf-8').read()
CN=re.compile(r'[\u4e00-\u9fff]')
VOID={'meta','br','hr','img','input','link'}
class P(HTMLParser):
    def __init__(s):
        super().__init__();s.st=[];s.err=[];s.ps=[];s.d=0
    def handle_starttag(s,t,a):
        if t in ('p',): s.ps.append(['',s.getpos()[0]]);s.d+=1
        if t not in VOID: s.st.append((t,s.getpos()[0]))
    def handle_endtag(s,t):
        if t=='p': s.d=max(0,s.d-1)
        if t in VOID: return
        if not s.st: s.err.append(f"L{s.getpos()[0]}: 多余 </{t}>");return
        top,ln=s.st.pop()
        if top!=t: s.err.append(f"L{s.getpos()[0]}: </{t}> vs <{top}>L{ln}")
    def handle_data(s,x):
        if s.d and s.ps: s.ps[-1][0]+=x
p=P();p.feed(src)
css=src.split('<style>')[1].split('</style>')[0] if '<style>' in src else ''
css_nc=re.sub(r'/\*.*?\*/','',css,flags=re.S)   # 剥掉 CSS 注释，避免注释里的示例被误判
body=re.sub(r'<style.*?</style>','',src,flags=re.S)
vis=len(CN.findall(re.sub(r'<[^>]+>',' ',body)))
ext=re.findall(r'(?:src|href)="(?!#)[^"]+"',src)
# ① 裸通用定位类（本 skill 的头号杀手）：.c1~.c9 / .fl / .pn / .cn 必须带作用域前缀
#    注意 .ch 是章节容器本身，裸写合法，不在黑名单
bare=re.findall(r'(?m)^\.(c[1-9]|fl|pn|cn)\s*\{',css_nc)
# ② .ch 配色必须用 k 前缀，禁止 .ch.c2（与环形节点类撞名）
bad_ch=re.findall(r'\.ch\.c[1-9]',css_nc)
# ③ 环形节点必须带 .loop 前缀
loop_bad=[r for r in re.findall(r'(?m)^\.cn\.c[1-9]\s*\{',css_nc)]
# ④ 段落长度
longp=[(l,len(CN.findall(t))) for t,l in p.ps if len(CN.findall(t))>80]
# ⑤ 视觉锚点数量
anchors=len(re.findall(r'class="(?:tower|pipe|loop|gates|duo|pair|meta|gloss|quiz|tldr)',src))
ok=lambda b:'OK' if b else '⚠️ 不达标'
print("未闭合标签:",p.st or "无")
print("结构错误  :",p.err or "无")
print(f"CSS 括号  : {css.count('{')}:{css.count('}')} ",ok(css.count('{')==css.count('}')))
print("外部依赖  :",ext or "无",ok(not ext))
print("裸通用类  :",bare or "无",ok(not bare))
print(".ch 配色类:",bad_ch or "无",ok(not bad_ch))
print("环形前缀  :",ok(not loop_bad))
print("视觉锚点  :",anchors,ok(anchors>=6))
print("超长段落  :",longp or "无",ok(not longp))
print("响应式断点:",ok('@media' in src))
print("行内脚本  :",ok('<script' not in src))
print(f"可见中文  : {vis} 字")
PY
```

**必测**：造一个只改裸类名的副本，确认 `裸通用类` 一行报不达标 —— 恒过的检查等于没测。

---

## 反面案例

❌ **术语开头**：
> 项目基于 Spring Boot，通过 `@SpringBootApplication` 的组件扫描机制加载各模块 Bean……

✅ **人话开头**：
> 这个项目像一个**养老院**：有人在大门口登记，有人在档案室查资料，还有 8 个部门各管一摊。
> 电脑要跑起来，先得有人按下**总电闸**——那一行代码就是 `SpringBootApplication`。

❌ **每章都配同一个图**：3 章全用竖向楼 → 视觉疲劳，读者跳过。
✅ 换元件：章 1 比喻卡、章 2 竖向楼、章 3 环形闭环、章 4 双栏对照、章 5 表格。
