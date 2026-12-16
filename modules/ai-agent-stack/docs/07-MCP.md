# 07 · MCP：给 Agent 接外部工具

> MCP（Model Context Protocol）让 Agent 能查文档、抓网页、操作 Git、调用图片生成等。OpenCode V2 的 MCP 配置统一在 `mcp.servers` 下。

---

## 1. 两种 MCP

```mermaid
flowchart LR
  OC[OpenCode] --> L[local MCP<br/>本机进程]
  OC --> R[remote MCP<br/>HTTP / OAuth]
  L --> F[fetch / git / chrome / magpie-image]
  R --> C[context7 / deepwiki]
```

| 类型 | 配置 | 适合 |
|---|---|---|
| `local` | `command` + `environment` | 本机工具、需要文件 / 浏览器权限 |
| `remote` | `url` | SaaS、文档、远程 API |

---

## 2. 本仓库默认的 6 个 MCP

| 名称 | 类型 | 作用 | 依赖 |
|---|---|---|---|
| `context7` | remote | 查库 / 框架最新文档 | 网络 |
| `deepwiki` | remote | GitHub 仓库 wiki / 代码问答 | 网络 |
| `chrome-devtools` | local | 浏览器调试 / 性能分析 | Node / npx |
| `fetch` | local | 网页抓取 | uv / uvx |
| `git` | local | Git 仓库操作 | uv / uvx |
| `magpie-image` | local | Magpie 图片生成 | Magpie.app |

### 2.1 context7

```jsonc
"context7": {
  "type": "remote",
  "url": "https://mcp.context7.com/mcp"
}
```

用途：写代码前查库的最新 API，避免用过时知识。

### 2.2 deepwiki

```jsonc
"deepwiki": {
  "type": "remote",
  "url": "https://mcp.deepwiki.com/mcp"
}
```

用途：理解 GitHub 仓库结构、问实现细节。

### 2.3 chrome-devtools

```jsonc
"chrome-devtools": {
  "type": "local",
  "command": ["npx", "-y", "chrome-devtools-mcp@latest"],
  "environment": {
    "CHROME_DEVTOOLS_MCP_NO_USAGE_STATISTICS": "1",
    "DO_NOT_TRACK": "1"
  }
}
```

用途：浏览器调试、性能分析。首次用到时会下载 npm 包，需要网络。

### 2.4 fetch

```jsonc
"fetch": {
  "type": "local",
  "command": ["uvx", "mcp-server-fetch"],
  "environment": { "DO_NOT_TRACK": "1" }
}
```

用途：抓网页内容。`uv tool install mcp-server-fetch` 后可用。

### 2.5 git

```jsonc
"git": {
  "type": "local",
  "command": ["uvx", "mcp-server-git"],
  "environment": { "DO_NOT_TRACK": "1" }
}
```

用途：Git 仓库操作。`uv tool install mcp-server-git` 后可用。

### 2.6 magpie-image

```jsonc
"magpie-image": {
  "type": "local",
  "command": ["/Applications/magpie.app/Contents/MacOS/magpie", "mcp", "image"]
}
```

用途：图片生成。没装 Magpie 时会启动失败；可以临时 `"disabled": true`。

---

## 3. 配置形状（V2）

```jsonc
{
  "mcp": {
    "servers": {
      "example": {
        "type": "remote",
        "url": "https://mcp.example.com/mcp"
      },
      "local-example": {
        "type": "local",
        "command": ["/absolute/path/to/bin", "--flag"],
        "environment": {
          "API_KEY": "{env:MY_API_KEY}"
        },
        "disabled": false
      }
    }
  }
}
```

**禁止：**

```jsonc
{
  "mcp": {
    "example": { ... }   // V1 写法，V2 不认
  }
}
```

关闭某个 server：

```jsonc
"disabled": true
```

不要用 `"enabled": true`。

---

## 4. 查看状态

```bash
opencode mcp list
```

输出会显示每个 server 的 connected / failed / 需要登录。需要 OAuth 时，在 TUI 里打开 `/mcps` 登录。

---

## 5. 添加一个 MCP

### 5.1 远程（推荐用 CLI）

```bash
opencode mcp add my-server --global --url https://mcp.example.com/mcp
opencode mcp list
```

需要 OAuth 时：

```text
/mcps
```

在 TUI 里选择对应 server 登录。

### 5.2 本地

编辑 `~/.config/opencode/opencode.json`：

```jsonc
"my-local": {
  "type": "local",
  "command": ["/Users/<you>/.local/bin/my-mcp"],
  "environment": {
    "MY_TOKEN": "{env:MY_TOKEN}"
  }
}
```

注意：

- 用绝对路径，避免 GUI 环境 PATH 不全；
- 凭据用 `{env:NAME}`；
- 加完 `/reload` 或重启服务。

---

## 6. 凭据与 OAuth

| 场景 | 做法 |
|---|---|
| 远程支持 OAuth | 用 `/mcps` 登录，不要手写 token |
| 远程需要 header | 用 `{env:VAR}` 占位 |
| 本地需要 token | 环境变量 / keychain 注入 |
| 团队共享 | 只共享配置形状，不共享个人 token |

`opencode.json` 里的 `apiKey` 不应该出现真实密钥；本仓库的 Magpie provider 用 `magpie` 只是本地占位。

---

## 7. 排错

| 现象 | 原因 | 修复 |
|---|---|---|
| `MCP server 启动失败` | 命令路径错 / 依赖没装 | 手动执行 `command` 看报错 |
| `needs auth` | OAuth 没登录 | `/mcps` 登录 |
| `fetch / git 不可用` | `uvx` 不在 PATH | `uv tool install ...`，检查 PATH |
| `chrome-devtools 超时` | 首次下载 npm 包 | 预装 `npm i -g chrome-devtools-mcp` |
| `magpie-image` 失败 | Magpie 没装 / 路径不对 | 安装 Magpie，或先 `disabled: true` |
| 改完不生效 | 服务缓存 | `/reload` 或 `opencode service restart` |

### 看日志

```bash
tail -100 ~/.local/share/opencode/log/opencode.log
```

### 只启用一个 MCP 测试

临时把其他 MCP 设为 `disabled: true`，逐个排查。

---

## 8. 设计原则

1. **能用 CLI 就不加 MCP**：MCP 是给 Agent 的结构化接口，不是越多越好。
2. **本地 MCP 用绝对路径**：GUI 启动的 Agent 环境变量可能不完整。
3. **远程优先 OAuth**：不要在聊天里传 token。
4. **失败要可降级**：可选 MCP 用 `disabled` 控制，不要让一个失败拖垮启动。
5. **权限最小化**：只给需要的目录 / 仓库。

---

## 9. 一页速查

```bash
opencode mcp list
opencode mcp add <name> --global --url <url>
# TUI 内
/mcps
/reload
```
