# ai-profile · 个人 AI 配置备份

> 本仓库维护的模块（无上游）。内容由 `scripts/export.sh` 从本机生成，不手改。

```mermaid
flowchart LR
  subgraph OLD[旧 Mac]
    OC[~/.config/opencode<br/>AGENTS.md / skills / agents / commands / opencode.json / cli.json]
    AG[~/.agents<br/>bin / tests]
    PV[~/.config/ai-workstation/private.tsv<br/>不入库]
  end
  OC & AG -->|export.sh<br/>HOME → __HOME__<br/>私有值 → PRIVATE 占位符| M[modules/ai-profile]
  PV -.替换.-> M
  M -->|install.sh<br/>反向还原 + 覆盖前备份| NEW[新 Mac]
  PV2[private.tsv<br/>手动复制过去] -.还原.-> NEW
```

## 包含什么

| 路径 | 来源 | 说明 |
|---|---|---|
| `opencode/AGENTS.md` | `~/.config/opencode/AGENTS.md` | 全局规则（所有 Agent 通过软链共享） |
| `opencode/skills/` | `~/.config/opencode/skills/` | 全部 Skills；原来是软链的，复制真实内容，并在 `manifest.json` 记下来源 |
| `opencode/agents/` / `commands/` | 同名目录 | 个人子代理 / 命令 |
| `opencode/settings.json` | `opencode.json` 去掉 `mcp` / `instructions` / `plugins` | 模型、权限、provider、automations 等个人设置 |
| `opencode/cli.json` | `~/.config/opencode/cli.json` | CLI / TUI 设置 |
| `agents-home/` | `~/.agents/bin`、`~/.agents/tests` | 分发脚本与全局上下文自测 |
| `manifest.json` | 导出时生成 | Skills 文件数与软链来源 |

**不包含**：`ecc-*` 资产（工程增强层生成）、`plugins/`（Orca / Magpie 启动时自己写）、`service.json`、MCP 定义（由 ai-agent-stack 模板按新机器路径渲染）。

## 私有值

仓库是公开的。规则里的服务器 IP、飞书会话 ID、文档链接、真名这类信息写在本机的 `~/.config/ai-workstation/private.tsv`：

```text
# KEY<TAB>VALUE
ECS_HOST	<服务器 IP>
FEISHU_CHAT_ID	<oc_xxx>
```

| 阶段 | 行为 |
|---|---|
| 导出 | 值替换成 `{{PRIVATE:KEY}}`；规则 / 子代理里还有公网 IPv4、`oc_` / `ou_` ID、飞书文档链接，或常见凭据时**直接失败，不写入仓库** |
| 导入 | 有 `private.tsv` 就还原；没有就保留占位符并提示 |
| 换机 | 用 AirDrop / 密码管理器把 `private.tsv` 复制到新机器同一路径，再跑 `./bootstrap.sh --personal-only --config-only --yes` |

## 导入行为

| 对象 | 行为 |
|---|---|
| `AGENTS.md` / `cli.json` / 子代理 / 命令 | 内容不同才写；原文件先备份 |
| `opencode.json` | 只合并个人设置键，保留新机器上的 `mcp` / `instructions` / `plugins` |
| Skill 原来是软链 | 新机器上来源目录存在 → 恢复软链；不存在 → 复制仓库里的内容 |
| 其他 Skill | 内容不同才整体替换（原目录先备份）；`ecc-*` 不碰 |
| 备份位置 | `~/.ai-workstation/backups/<时间戳>/ai-profile/` |

## 命令

```bash
./modules/ai-profile/scripts/export.sh             # 本机 → 仓库
./modules/ai-profile/scripts/install.sh --dry-run  # 预览
./modules/ai-profile/scripts/install.sh            # 仓库 → 本机
./modules/ai-profile/tests/run.sh                  # 沙箱测试（含反例）
```
