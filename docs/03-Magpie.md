# 03 · Magpie：模型网关

> OpenCode 只认一个本地端点，模型、密钥、路由都交给 Magpie。
> 不装 Magpie 也能用，只是每个 provider 要各自配一遍。

---

## 1. 请求怎么走

```mermaid
flowchart LR
  A[OpenCode V2] -->|OpenAI 兼容| B[Magpie 本地网关<br/>127.0.0.1:3425]
  B --> C[模型 A]
  B --> D[模型 B]
  B --> E[模型 C]
  B --> F[路由 / 计费 / 缓存]
```

| 没有网关 | 有网关 |
|---|---|
| 每个工具各存一份 API Key | 密钥集中在 Magpie |
| 换模型改多处配置 | 改网关 / provider 一处 |
| 协议差异各自适配 | OpenCode 只连一个端点 |
| 用量分散 | 统一看用量 |

---

## 2. 安装与登录

```bash
brew install --cask magpie
open -a magpie
```

首次打开：

1. 登录 / 注册 Magpie；
2. 按引导完成模型 / 套餐配置；
3. 确认本地网关启动。

验证：

```bash
curl -s http://127.0.0.1:3425/v1/models | head -c 200
lsof -iTCP:3425 -sTCP:LISTEN -n -P
```

返回 JSON（含 `data` 数组）即正常。

---

## 3. OpenCode 侧配置

`~/.config/opencode/opencode.json`：

```jsonc
{
  "model": "magpie/<provider>/<model>#max",
  "small_model": "magpie/<provider>/<model>#fast",
  "providers": {
    "magpie": {
      "name": "magpie",
      "package": "aisdk:@ai-sdk/openai-compatible",
      "settings": {
        "apiKey": "magpie",
        "baseURL": "http://127.0.0.1:3425/v1"
      },
      "models": {
        "<provider>/<model>": {
          "settings": { "reasoningEffort": "max" },
          "variants": []
        }
      }
    }
  }
}
```

| 字段 | 作用 |
|---|---|
| `model` | 默认模型；`#max` 是 reasoning effort |
| `small_model` | 标题 / 摘要等轻量任务 |
| `package` | OpenAI 兼容协议 |
| `baseURL` | Magpie 默认 `http://127.0.0.1:3425/v1` |
| `apiKey` | 本地网关通常不校验；写 `magpie` 即可，不是云端密钥 |
| `models` | 显式声明可用模型 |

> `bootstrap.sh` 会用 `modules/ai-agent-stack/payload/opencode/model.default` 渲染默认模型。
> 想换模型：改 `model.default` 后跑 `./bootstrap.sh --config-only --yes`，或直接编辑 `opencode.json`。

---

## 4. 选模型与切换

```bash
opencode models          # 看可用模型
opencode                 # TUI 里 /connect 或模型面板
```

| 场景 | 建议 |
|---|---|
| 复杂架构 / 长上下文 | 高 reasoning（`#max`） |
| 日常小改 | 中 / 低 effort，快模型 |
| 标题 / 摘要 | `small_model`，便宜快 |
| 子代理检索 / 格式化 | 便宜模型 |

> 模型 ID 会随 Magpie 套餐变化；以 `opencode models` 输出为准。

---

## 5. 不用 Magpie 的接法

OpenCode 原生支持多个 provider：

```text
/connect → OpenCode Zen / Anthropic / OpenAI / DeepSeek / OpenRouter
```

或者手动改 `opencode.json` 的 `providers`，删掉 `magpie`，用 OpenCode 内置 provider。
**API Key 不要写进仓库**；用 keychain / 环境变量 / OpenCode 凭据存储。

---

## 6. 成本控制

| 做法 | 效果 |
|---|---|
| 日常用 `small_model` | 标题 / 摘要不烧主模型 |
| 复杂任务才开 `#max` | 减少无谓推理 |
| 用 Magpie 看用量 | 按 provider / 模型统计 |
| 子代理分配便宜模型 | 检索 / 格式化不烧贵模型 |
| 长上下文先裁剪 | 不把整个仓库塞进去 |

---

## 7. 排错

| 现象 | 原因 | 修复 |
|---|---|---|
| `connection refused 127.0.0.1:3425` | Magpie 没启动 / 改端口 | 打开 Magpie；检查端口 |
| `401 / 403` | 密钥失效 / 套餐过期 | 重新登录 |
| `404 model not found` | 模型 ID 拼错 / 套餐不含 | `opencode models` 看列表 |
| `429` | 限流 / 额度用完 | 等待 / 换模型 / 升级 |
| `opencode models` 为空 | 配置没加载 | 检查 JSON 语法 |
| 响应很慢 | 模型 / 网络 / effort 太高 | 降 effort、换模型、测网络 |

```bash
# 谁在监听 3425
lsof -iTCP:3425 -sTCP:LISTEN -n -P

# OpenCode 日志
tail -100 ~/.local/share/opencode/log/opencode.log
```

---

## 8. 安全边界

- Magpie / provider 密钥只存在 Magpie 自己的配置或 keychain；
- 不写进 `opencode.json`、`AGENTS.md`、Skill；
- 不提交 `~/.config/magpie/`；
- 团队共享「怎么连」，不共享「我的密钥」。

---

## 9. 深入阅读

- `modules/ai-agent-stack/docs/03-模型网关.md`
- `modules/ai-agent-stack/docs/11-排错.md`
