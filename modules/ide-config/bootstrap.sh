#!/usr/bin/env bash
# 新 Mac 一键导入 VSCode + OpenIDEA 配置。
# 本模块内置在 ai-workstation 的 modules/ide-config（原 mac-ide-config 仓库已并入）：
#   gh repo clone webxiongda/ai-workstation ~/ai-workstation && ~/ai-workstation/modules/ide-config/bootstrap.sh
# 参数会透传给 scripts/install.sh（如 --no-apps / --no-extensions / --only vscode|openidea|idea）
set -euo pipefail
REPO="${REPO:-webxiongda/ai-workstation}"
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"

if [[ -n "$SELF_DIR" && -f "$SELF_DIR/scripts/install.sh" ]]; then
  MODULE_DIR="$SELF_DIR"
  git -C "$MODULE_DIR" pull --ff-only 2>/dev/null || true
else
  DEST="${DEST:-$HOME/ai-workstation}"
  if [[ -d "$DEST/.git" ]]; then
    git -C "$DEST" pull --ff-only
  elif command -v gh >/dev/null 2>&1; then
    gh repo clone "$REPO" "$DEST"
  else
    git clone "https://github.com/$REPO.git" "$DEST"
  fi
  MODULE_DIR="$DEST/modules/ide-config"
fi
bash "$MODULE_DIR/scripts/install.sh" "$@"
