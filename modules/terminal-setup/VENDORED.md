# Vendored snapshot

- Upstream: https://github.com/webxiongda/terminal-setup
- License: MIT
- Snapshot: `19c69de`

本目录只保留 `setup.sh`、`configs/`、`docs/`、`scripts/`、README 和 LICENSE：

- **macOS**：完整支持（Homebrew / cask 字体）；
- **Linux**：`bin/` 与 `fonts/` 未内置，Linux 的捆绑二进制 / 字体兜底不可用；需要 Linux 支持时使用上游仓库。

这样做的原因：把 45MB Linux 二进制和 10MB 字体排除，保持本仓库可 clone、可审阅。
