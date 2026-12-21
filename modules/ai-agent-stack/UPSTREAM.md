# Upstream

- Repo: https://github.com/webxiongda/ai-agent-stack
- License: MIT
- Snapshot: `58d50cce95c5df860ae4aefba7f05e5b155e543c`
- This directory is a full source snapshot of the upstream repo at that commit.
- Local patch 2026-12-21: default model 改为 `deepseek-v4.1-flash-ultrafast#max` 并补齐 `max` variant（上游仓库当前 404，无法先改上游）。
- Local patch 2026-12-22: `lib/terminal.sh` 默认改用同级内置的 `../terminal-setup`（上游 webxiongda/terminal-setup 已删除）；只有显式设置 `TERMINAL_REPO` 才会 git clone。
