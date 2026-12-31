---
name: tool-call-reliability
description: 用 computer/eval 操作 macOS 桌面 GUI（Navicat、IDEA、系统设置、浏览器）或排查工具调用反复失败、窗口找不到、AX ref 失效、AXPress 无响应、输入框写不进去、bash 探测报错时使用；也用于让 OMP 的工具调用更顺畅
version: "1.0.0"
---

# 工具调用稳定性手册

## 适用场景

- 用 `computer` 控制 Navicat / IDEA / Chrome / 系统设置等 GUI
- 工具调用反复失败：窗口 id 失效、`AxUnconfirmed`、`AxFailed`、`StaleRef`
- bash 探测命令 exit 1 中断后续步骤
- `todo` 参数报 schema 错误

## 铁律

1. **先读文档**：会话内第一次做桌面自动化前，`read xd://eval/computer`。
2. **枚举窗口用 `computer.windows({app?})`**，没有 `computer.window.list`。
3. **窗口 id 会变**：每次动作后重新 `computer.windows()`；不要跨步骤复用旧 id。
4. **`AxUnconfirmed` 不等于失败**：动作可能已经生效（比如弹出了 modal）。先 `windows()` + `ax()`/`screenshot()` 观察，再决定下一步；NEVER 直接重试同一个 ref。
5. **`AxFailed ... not supported`**：该元素没有 `AXPress`，改用 `el.click()`。
6. **密码框/secure textfield**：`click()` 聚焦后 `type()`；`setValue` 报 “value could not be confirmed” 时不要反复 `setValue`，改用键盘输入。
7. **modal/sheet 出现后**：原窗口可能暂时不可交互，重新枚举窗口，对新窗口操作。
8. **同一棵 AX 树连续读两次都没找到控件**：换路线（截图 + 像素点击、菜单、键盘导航），不要读第三次。
9. **动作后必须验证**：`ax()` 中看到预期字段/行，或截图确认，再进入下一步。
10. **坐标体系不要混**：像素点击用最近一次整窗截图的坐标；AX 坐标是全局桌面坐标。

## 标准流程

```js
// 1. 找到窗口 + 读界面
let win = await computer.window({ app: "Navicat Premium Lite" });
await win.screenshot();
const tree = await win.ax({ maxDepth: 12 });

// 2. 用 ref 操作；press 可能弹 modal
await win.ref("e123").press();

// 3. 等一下再重新枚举，不要假设原窗口还能用
await new Promise(r => setTimeout(r, 800));
const wins = await computer.windows({ app: "Navicat Premium Lite" });

// 4. 观察结果，再继续
win = await computer.window({ app: "Navicat Premium Lite", title: "新建连接" });
console.log(await win.ax({ maxDepth: 12 }));
```

多步可预测动作可以用 `computer.run`，把动作和验证放在同一次调用里：

```js
await computer.run(async ({ desktop, wait }) => {
  const w = await desktop.window({ app: "Navicat Premium Lite" });
  await w.ref("e123").press();
  await wait(800);
  return await desktop.windows({ app: "Navicat Premium Lite" });
});
```

## bash 健壮性

- 探测可能不存在的路径：`test -e "$p" && ...`，或 `2>/dev/null`；不要让探测的 exit 1 中断整条链。
- 独立探测用 `;` 连接，不要用 `&&`。
- 删目录：`rm -r`；删前 `test -d`。
- `du -sh */` 遇到普通文件会报错：先 `find . -maxdepth 1 -type d` 过滤。
- 移动/重命名后立刻 `test -d "$newpath"` 验证；目录重排后旧路径会失效，用新路径重新开始。
- 长任务（解压、下载、构建、全盘扫描）：`bash` 用 `async: true` + 日志，或加 `timeout`，不要阻塞会话。
- 看到 “Ran in a temporary shell while the session shell is busy”：上一条命令还在跑；等它结束，或把新命令写成独立调用。

## todo 参数

```
初始化：{ op: "init", list: [{ phase: "阶段名", items: ["任务1", "任务2"] }] }
追加：  { op: "append", items: ["任务3"], phase: "阶段名" }
开始：  { op: "start", task: "<逐字任务文本>" }
完成：  { op: "done", task: "<逐字任务文本>" }
```

`items` 只能是字符串数组；`phase` 是独立字段；`op` 必填。

## 环境自检（一次性）

- 权限：`await computer.capabilities()`，`capturePermission` / `inputPermission` / `axPermission` 应全部为 `granted`。
- 浏览器中继：`omp browser-relay install`，然后在 `chrome://extensions` 开启开发者模式，加载 `~/.omp/browser-relay/extension`，工具栏徽标显示 on。
- Chrome AppleScript：菜单栏「查看 > 开发者 > 允许 Apple 事件中的 JavaScript」（只有走 AppleScript 路线才需要；优先用 browser relay）。
- 完全磁盘访问：系统设置 > 隐私与安全性 > 完全磁盘访问，加入终端 / OMP（读取 `~/.Trash`、`TCC.db` 时需要）。

## 失败升级规则

- 同一操作连续失败 **2 次**：停下，换路线（AX ↔ 像素 ↔ 菜单 ↔ 快捷键），不要第三次重试。
- 工具明确说“没有权限 / 系统拒绝”：不要改系统安全设置绕过；把需要用户点的项目一次性列出来。
- 用户中途接管（`UserIntervened`）：以界面现状为准继续，NEVER 撤销或覆盖用户输入。
