---
name: feishu
description: 飞书/Lark 操作入口。当用户提到飞书、Lark、feishu、lark-cli，或需要操作飞书相关功能（消息、文档、日历、多维表格、知识库、邮箱、任务、会议、审批、通讯录、云盘、幻灯片、画板、OKR、考勤等）时使用此 skill。
---

# 飞书 CLI 操作入口

使用 `lark-cli` 命令行工具操作飞书/Lark。

## 前置检查

```bash
lark-cli auth status
```

确认已登录。如未登录：

```bash
lark-cli auth login --recommend
```

## 常用命令速查

### 消息 (im)
```bash
lark-cli im +messages-send --chat-id <chat_id> --text "内容"
lark-cli im +messages-list --chat-id <chat_id>
lark-cli im +chat-list
```

### 日历 (calendar)
```bash
lark-cli calendar +agenda
lark-cli calendar +event-create --summary "标题" --start "2026-09-28 10:00" --end "2026-09-28 11:00"
```

### 文档 (docs)
```bash
lark-cli docs +create --doc-format markdown --content "# 标题"
lark-cli docs +fetch --doc-token <token>
```

### 多维表格 (base)
```bash
lark-cli base +record-list --app-token <token> --table-id <id>
```

### 任务 (task)
```bash
lark-cli task +get-my-tasks
```

### 云盘 (drive)
```bash
lark-cli drive +upload --file /path/to/file
lark-cli drive +search --query "关键词"
```

### 知识库 (wiki)
```bash
lark-cli wiki +node-list --space-id <id>
```

### 邮箱 (mail)
```bash
lark-cli mail +message-list
```

### 通讯录 (contact)
```bash
lark-cli contact +user-search --query "姓名"
```

### 审批 (approval)
```bash
lark-cli approval +todo-list
```

### 会议 (vc)
```bash
lark-cli vc +meeting-list
```

### 幻灯片 (slides)
```bash
lark-cli slides +create --title "标题"
```

### 表格 (sheets)
```bash
lark-cli sheets +create --title "标题"
```

## 通用规则

- 所有命令支持 `--format json|pretty|table|ndjson|csv` 控制输出格式
- 写入操作建议先加 `--dry-run` 预览
- 分页用 `--page-all` 自动翻页
- 身份切换：`--as user` 或 `--as bot`
- 不确定参数时先查 `lark-cli <service> --help` 或 `lark-cli schema <service.resource.method>`

## 完整能力

运行 `lark-cli skills list` 查看所有 28 个内置 skill 的详细能力说明。
