---
name: tech-fast-to-beginner-workflow
description: 把一篇技术快讯 / 论文摘要 / GitHub 介绍自动做成「小白版图解网页」，并把整套流程固化成能反复替我干活的 OMP 工作流。当用户说「这个工作流帮我 down 下来」「结合我现在的 OMP 做一个工作流」「集成一个 Skills 工作流为我干活」「把每一个细节点从第一步到最后一步列举出来」「小白看不懂」「讲的东西太多太乱」「生成一个这种 HTML」「把这篇做成图解」时使用。先遵守 html-beginner-guide 的硬性规则，再按 8 步流水线产出单文件 HTML、跑自测脚本（含裸类名反面必测）、浏览器三档视口实测、open 打开，最后把流程本身落盘成 Skill 供一句话触发。
---

# 技术快讯 → 小白版图解 · 8 步工作流

## 一句话定位

把「看不懂的技术文章」变成「一张小白能看懂的图解」+「一个能反复用的按钮」。
每跑一次，产出两个东西：一份 HTML 成品，和一份从第一步到最后一步的细节点清单。

## 何时用 / 何时不用

- 用：读者完全小白、原文术语密集、需要把每一步细节点列全、要沉淀成可复用流程。
- 不用：读者已懂技术只要快速回忆 → 改走 `html-diagram-teach`；用户只说「画个图」也走它。
- 分界口诀：说「图解 / 画个图」→ `html-diagram-teach`；说「讲的东西太多 / 小白看不懂 / 做成工作流」→ 本工作流。

## 目录与命名约定

|项|约定|
|---|---|
|HTML 成品目录|有明确项目上下文 → 放原文件旁边；无 → `~/.omp/docs/<YYYY-MM-DD>/`|
|HTML 文件名|`<主题>-小白版图解.html`|
|Skill 唯一源|`~/.config/magpie/library/skills/<name>/SKILL.md`|
|OMP 可见性|`~/.omp/agent/skills/<name>` 软链指向上面的目录|
|辅助镜像|`~/.agents/skills/<name>` 可同样软链|
|注册命令|`magpie library skill agents <name> omp,opencode`（CLI 不在 PATH 时，用软链达成等效）|

## 强制工作流程（8 步，每步附验收方式）

### 第 1 步 · 接住原料（Ingest）

细节点：
1.1 丢进来的可以是技术快讯、论文摘要、README、公众号文案，任意一段文本。
1.2 不解释、不改写、不翻译，先把原文落盘成「原料卡」。
1.3 链接、数字、版本号、命令原样保留（例：GitHub 地址、arXiv 编号、5.32s→1.62s、`pip install -e .`）。
1.4 记出处与日期，方便半年后回查。
1.5 先判断读者：完全小白走本流程；已懂技术只要回忆 → 转 `html-diagram-teach`。

验收：原料卡里能逐字找到原文的全部数字、命令、URL，一处不漏。

### 第 2 步 · 抓骨架（Skeleton）

细节点：
2.1 通读，圈出 3–6 个「必须记住的点」，超了就砍。
2.2 每个点写成一句不含术语的大白话结论。
2.3 把原文的数字 / 命令 / 链接挂到对应点上。
2.4 先输出一张「点 → 生活比喻 → 用哪个图」对照表，写下来再动手。

验收：对照表行数在 3–6 之间，且每行的大白话里没有英文术语。

### 第 3 步 · 配比喻（Metaphor）

细节点：
3.1 每个点从常用比喻对照表挑一个生活比喻（总电闸 / 楼层 / 快递 / 门禁 / Excel 表 / 安检口…）。
3.2 顺序必须是「人话 → 术语」，反过来小白就懵。
3.3 一个点一个比喻，比喻要对得上真实动作，不能只图好看。
3.4 别让相邻两章用同一个比喻。

验收：每章都有一张比喻卡，卡里先出现人话、后出现黑话。

### 第 4 步 · 画图（Visual）

细节点：
4.1 每章至少 1 个非纯文字块：比喻卡 / 竖向楼 / 管道 / 环形闭环 / 关卡条 / 双栏 / 对错对照 / 表格。
4.2 相邻章节换元件；禁止 3 章连续用同一个图。
4.3 全部纯 CSS，零图片、零外链、零 `<script>`。
4.4 类名必须带作用域前缀：章节配色用 `k1~k9`，环形节点 `.loop .cn.cN`，楼层 `.tower .fl`，管道 `.pipe .pn`。
4.5 严禁裸写 `.c1{}` / `.fl{}` / `.pn{}` / `.cn{}`，严禁 `.ch.c2` 这种与环形节点撞名的配色类。

验收：全文搜索裸通用类为 0；每章都有一个图形块；元件种类 ≥ 5。

### 第 5 步 · 写网页（Compose）

细节点：
5.1 页面第一个块必须是「一句话说清」结论卡。
5.2 段落 ≤80 字，单章 ≤4 段，超了拆成列表或图。
5.3 术语第一次出现用 `<span class="jargon" data-real="英文">人话</span>` 双写。
5.4 页尾必须有名词小抄表 + 三秒自测折叠题。
5.5 自包含：单个 HTML、内联 `<style>`、无 CDN / 图片 / 外链字体 / `<script>`；正文里的 URL 写成纯文本，不要加 `href` / `src`。
5.6 必须有 `@media (max-width:640px)`，窄屏降列、字号回退、不出现横向滚动。
5.7 中文正文、中文注释说明；代码 / 命令 / 报错原文保持英文。

验收：自测脚本 12 项全 OK（见下）。

### 第 6 步 · 出厂质检（Self-test）

细节点：
6.1 跑下方自测脚本，逐行看 OK / ⚠️：未闭合标签、结构错误、CSS 括号、外部依赖、裸通用类、`.ch` 配色类、环形前缀、超长段落、视觉锚点 ≥6、响应式断点、无行内脚本、可见中文字数。
6.2 **必测反面用例**：复制成品为副本，只把一处 `.loop .cn.c1` 改成裸 `.c1`，再跑脚本，确认「裸通用类」一行报 ⚠️。恒过的检查等于没测。
6.3 不达标就改，改完重跑，直到全 OK；反面副本测完删掉。

验收：成品全 OK；反面副本在「裸通用类」一行报 ⚠️。

### 第 7 步 · 浏览器三档实测（Browser QA）

细节点：
7.1 `open <绝对路径>` 用默认浏览器打开成品。
7.2 网页相关操作默认走 `ego-browser`：先 `ego-browser skill` 加载指南，再用 `ego-browser nodejs` 脚本执行，结束时 `task.finish()`。
7.3 用 `page.cdp("Emulation.setDeviceMetricsOverride", {...})` 设三档视口：桌面 1280×900 / 平板 768×1024 / 手机 375×812。
7.4 每档用 `page.evaluate()` 查：`document.documentElement.scrollWidth <= clientWidth`、章节卡片 rect 不互相重叠、环形节点不错位、表格不溢出。
7.5 边界破坏：空标题、超长文本、快速缩放都不塌；截图留证。
7.6 通过后 `await task.finish({ keep: [] })` 收尾。

验收：三档都无横向滚动、无卡片重叠；截图与 evaluate 结果一致。

### 第 8 步 · 固化成 Skill 复用（Ship）

细节点：
8.1 把上面 8 步写成 `SKILL.md`，frontmatter 必须有 `name` + `description`，description 里塞用户会说的原话。
8.2 落到 skills 唯一源 `~/.config/magpie/library/skills/<name>/`。
8.3 给 `~/.omp/agent/skills/<name>` 建软链，OMP 才能发现它。
8.4 `magpie library skill agents <name> omp,opencode` 分配可见范围；CLI 不在 PATH 时软链即等效。
8.5 以后只要说「把这个做成小白版图解」，工作流自动跑完第 1–7 步并交付细节点清单。

验收：`ls -l ~/.omp/agent/skills/<name>` 指向唯一源；新会话里报一句触发词能命中本 Skill。

## 自测脚本（第 6 步用）

```bash
python3 - "$HTML" <<'PY'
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
css_nc=re.sub(r'/\*.*?\*/','',css,flags=re.S)
body=re.sub(r'<style.*?</style>','',src,flags=re.S)
vis=len(CN.findall(re.sub(r'<[^>]+>',' ',body)))
ext=re.findall(r'(?:src|href)="(?!#)[^"]+"',src)
bare=re.findall(r'(?m)^\.(c[1-9]|fl|pn|cn)\s*\{',css_nc)
bad_ch=re.findall(r'\.ch\.c[1-9]',css_nc)
loop_bad=[r for r in re.findall(r'(?m)^\.cn\.c[1-9]\s*\{',css_nc)]
longp=[(l,len(CN.findall(t))) for t,l in p.ps if len(CN.findall(t))>80]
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

## 交付格式

回复里必须把「第 1 步 → 第 8 步」逐步列出，每步带细节点编号（1.1、1.2…），
并给出 HTML 与 SKILL.md 的绝对路径、自测与实测结论（跑了什么、结果是什么）。
未跑的检查如实说明，不把「没跑」写成「通过」。

## 反面案例（别踩）

- ❌ 术语开头：「项目基于 Sparse Attention，通过 Indexer 计算 Score Matrix 再取 Top-K」。
- ✅ 人话开头：「它像地铁安检：先抽几排估个分数线，过线的才进小屋，最后精确点人」。
- ❌ 三章全用竖向楼 → 视觉疲劳，读者直接跳过。
- ❌ 裸写 `.c1{}` → 跨章节误命中，第 2/3/4 章卡片叠在一起（本仓库真实踩过）。
